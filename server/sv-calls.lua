local RING_SECONDS <const> = 20
local CHANNEL_BASE <const> = 7000

local TEST_NUMBER <const> = "555-0000"
local TEST_LINE <const> = 0

local SPEAKER_RADIUS <const> = 3.0
local listening = {}

local calls = {}
local inCall = {}
local nextId = 0

local function digits(number)
    return type(number) == "string" and number:gsub("%D", "") or ""
end

AddEventHandler("hype-addictions:server:ready", function()
    if not pcall(MySQL.query.await, "SELECT duration FROM hype_addictions_phone_calls LIMIT 0") then
        pcall(MySQL.query.await, "ALTER TABLE hype_addictions_phone_calls ADD COLUMN duration INT NULL")
    end
end)

local function findPhone(number)
    local open = GetOpenPhoneSources()
    for source, serial in pairs(open) do
        local sim = GetPhoneSim(source)
        if sim and digits(sim) == number then return source, serial, sim end
    end

    local item = GetSettings("dealers").phone.item
    local core = exports['hype-core']
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)
        if source and not open[source] then
            for _, entry in ipairs(core:GetItemSlots(source, item) or {}) do
                local metadata = entry.metadata or {}
                if metadata.sim and digits(metadata.sim) == number and (tonumber(metadata.battery) or 0) > 0 then
                    return source, metadata.serial, metadata.sim
                end
            end
        end
    end
end

FindPhoneByNumber = findPhone

local function setVoice(source, channel)
    if source == TEST_LINE then return false end
    local ok, voice = pcall(function() return exports['hype-core']:SetPlayerCall(source, channel) end)
    return ok and voice == true
end

local function finish(call, reason)
    if not calls[call.id] then return end
    calls[call.id] = nil
    inCall[call.caller], inCall[call.callee] = nil, nil

    local duration = call.startedAt and (os.time() - call.startedAt) or nil

    for player in pairs(call.muted or {}) do
        local peer = player == call.caller and call.callee or call.caller
        if peer ~= TEST_LINE and GetPlayerName(peer) then
            TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = player, muted = false, ended = true })
            for listener in pairs(call.speakers and call.speakers[player] or {}) do
                TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = listener, muted = false, ended = true })
            end
        end
    end

    for _, listeners in pairs(call.speakers or {}) do
        for listener in pairs(listeners) do
            listening[listener] = nil
            if not inCall[listener] then setVoice(listener, 0) end -- the listener may be on a call of their own by now
        end
    end
    if call.state == "active" then
        setVoice(call.caller, 0)
        setVoice(call.callee, 0)
    end

    if call.state == "active" then
        LogCall(call.callerSerial, call.calleeNumber, nil, "out_answered", duration)
        LogCall(call.calleeSerial, call.callerNumber, nil, "in_answered", duration)
    else
        LogCall(call.callerSerial, call.calleeNumber, nil, "no_answer")
        LogCall(call.calleeSerial, call.callerNumber, nil, reason == "declined" and "declined" or "missed")
    end

    local text = call.state == "active" and "ended" or reason == "declined" and "declined" or "no_answer"
    for _, source in ipairs({ call.caller, call.callee }) do
        if source ~= TEST_LINE and GetPlayerName(source) then TriggerClientEvent("hype-addictions:client:call-ended", source, { id = call.id, reason = text }) end
    end
end

function StartPlayerCall(source, number, shown)
    local callerSim = GetPhoneSim(source)
    local callerSerial = GetPhoneSerial(source)
    local stale = inCall[source] and calls[inCall[source]]
    if stale and stale.caller == source then
        finish(stale, "ended")
    elseif inCall[source] then
        return Fail(locale("error_call_in_progress"))
    end

    if callerSim and digits(callerSim) == number then
        LogCall(callerSerial, shown, nil, "busy")
        return Success({ busy = true })
    end

    if Config.Debug and number == digits(TEST_NUMBER) then
        nextId = nextId + 1
        local call = {
            id = nextId, caller = source, callee = TEST_LINE, callerSerial = callerSerial,
            callerNumber = callerSim or "", calleeNumber = TEST_NUMBER, state = "ringing",
        }
        calls[call.id] = call
        inCall[source] = call.id

        SetTimeout(math.random(2000, 3000), function()
            if calls[call.id] ~= call or call.state ~= "ringing" then return end
            if not GetPlayerName(source) then return finish(call, "lost") end
            call.state = "active"
            call.startedAt = os.time()
            TriggerClientEvent("hype-addictions:client:call-active", source, { id = call.id })
        end)

        return Success({ call = call.id, number = TEST_NUMBER })
    end

    local target, serial, sim = findPhone(number)
    if not target then
        LogCall(callerSerial, shown, nil, "unknown")
        return Success({ unknown = true })
    end

    if target == source or inCall[target] then
        LogCall(callerSerial, sim or shown, nil, "busy")
        return Success({ busy = true })
    end

    nextId = nextId + 1
    local call = {
        id = nextId,
        caller = source,
        callee = target,
        callerSerial = callerSerial,
        calleeSerial = serial,
        callerNumber = callerSim or "",
        calleeNumber = sim or shown,
        state = "ringing",
    }
    calls[call.id] = call
    inCall[source], inCall[target] = call.id, call.id

    TriggerClientEvent("hype-addictions:client:call-incoming", target, { id = call.id, number = call.callerNumber })

    SetTimeout(RING_SECONDS * 1000, function()
        if calls[call.id] and calls[call.id].state == "ringing" then finish(call, "missed") end
    end)

    return Success({ call = call.id, number = call.calleeNumber })
end

local function ownCall(source, id)
    local call = calls[tonumber(id) or -1]
    if call and (call.caller == source or call.callee == source) then return call end
end

lib.callback.register("hype-addictions:server:call-answer", function(source, id)
    local call = ownCall(source, id)
    if not call or call.callee ~= source or call.state ~= "ringing" then return Fail(locale("error_call_gone")) end

    local sim = GetPhoneSim(source)
    if not IsPhoneOpenServer(source) or not sim or digits(sim) ~= digits(call.calleeNumber) then
        return Fail(locale("error_call_wrong_phone"))
    end

    call.state = "active"
    call.startedAt = os.time()

    local channel = CHANNEL_BASE + call.id
    local voice = setVoice(call.caller, channel)
    setVoice(call.callee, channel)
    if not voice and call.caller ~= TEST_LINE then Debug("warning", "phone call %s has no voice: hype-core voice module, pma-voice or saltychat missing", call.id) end

    for _, player in ipairs({ call.caller, call.callee }) do
        if player ~= TEST_LINE and GetPlayerName(player) then
            TriggerClientEvent("hype-addictions:client:call-active", player, { id = call.id })
        end
    end
    return Success()
end)

lib.callback.register("hype-addictions:server:call-mute", function(source, id, muted)
    local call = ownCall(source, id)
    if not call or call.state ~= "active" then return Fail(locale("error_call_gone")) end
    if call.heldBy then return Fail(locale("error_call_on_hold")) end

    muted = muted == true
    call.muted = call.muted or {}
    call.muted[source] = muted or nil

    local peer = call.caller == source and call.callee or call.caller
    if peer ~= TEST_LINE and GetPlayerName(peer) then
        TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = source, muted = muted })
        for listener in pairs(call.speakers and call.speakers[source] or {}) do
            TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = listener, muted = muted })
        end
    end
    return Success({ muted = muted })
end)

lib.callback.register("hype-addictions:server:call-hold", function(source, id, held)
    local call = ownCall(source, id)
    if not call or call.state ~= "active" then return Fail(locale("error_call_gone")) end

    held = held == true
    if held and call.heldBy then return Fail(locale("error_call_on_hold")) end
    if not held and call.heldBy ~= source then return Fail(locale("error_call_on_hold")) end

    call.heldBy = held and source or nil
    local channel = held and 0 or CHANNEL_BASE + call.id
    setVoice(call.caller, channel)
    setVoice(call.callee, channel)
    for _, listeners in pairs(call.speakers or {}) do
        for listener in pairs(listeners) do setVoice(listener, channel) end
    end

    for _, player in ipairs({ call.caller, call.callee }) do
        if player ~= TEST_LINE and GetPlayerName(player) then
            TriggerClientEvent("hype-addictions:client:call-hold", player, { id = call.id, held = held, mine = player == source })
        end
    end
    return Success({ held = held })
end)

local function peerOf(call, owner)
    return call.caller == owner and call.callee or call.caller
end

local function removeListener(call, owner, listener)
    local listeners = call.speakers and call.speakers[owner]
    if not listeners or not listeners[listener] then return end
    listeners[listener] = nil
    listening[listener] = nil
    if not inCall[listener] then setVoice(listener, 0) end -- don't cut a call the listener has since joined

    local peer = peerOf(call, owner)
    if call.muted and call.muted[owner] and peer ~= TEST_LINE and GetPlayerName(peer) then
        TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = listener, muted = false, ended = true })
    end
end

lib.callback.register("hype-addictions:server:call-speaker", function(source, id, on)
    local call = ownCall(source, id)
    if not call or call.state ~= "active" then return Fail(locale("error_call_gone")) end

    call.speakers = call.speakers or {}
    if on == true then
        call.speakers[source] = call.speakers[source] or {}
    elseif call.speakers[source] then
        for listener in pairs(call.speakers[source]) do removeListener(call, source, listener) end
        call.speakers[source] = nil
    end
    return Success({ on = call.speakers[source] ~= nil })
end)

CreateThread(function()
    while true do
        Wait(1000)

        for _, call in pairs(calls) do
            if call.state == "active" and call.speakers then
                for owner, listeners in pairs(call.speakers) do
                    local ownerPed = GetPlayerPed(owner)
                    local here = ownerPed ~= 0 and GetEntityCoords(ownerPed) or nil

                    for listener in pairs(listeners) do
                        local ped = GetPlayerPed(listener)
                        if not here or ped == 0 or #(GetEntityCoords(ped) - here) > SPEAKER_RADIUS + 1.0 then
                            removeListener(call, owner, listener)
                        end
                    end

                    if here then
                        for _, id in ipairs(GetPlayers()) do
                            local player = tonumber(id)
                            if player and player ~= call.caller and player ~= call.callee and not listeners[player]
                                and not inCall[player] and not listening[player] then
                                local ped = GetPlayerPed(player)
                                local busy = (tonumber(Player(player).state.callChannel) or 0) ~= 0
                                if ped ~= 0 and not busy and #(GetEntityCoords(ped) - here) <= SPEAKER_RADIUS then
                                    listeners[player] = true
                                    listening[player] = call.id
                                    if not call.heldBy then setVoice(player, CHANNEL_BASE + call.id) end

                                    local peer = peerOf(call, owner)
                                    if call.muted and call.muted[owner] and peer ~= TEST_LINE and GetPlayerName(peer) then
                                        TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = player, muted = true })
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end)

lib.callback.register("hype-addictions:server:call-decline", function(source, id)
    local call = ownCall(source, id)
    if not call then return Fail(locale("error_call_gone")) end
    finish(call, call.state == "ringing" and call.callee == source and "declined" or "ended")
    return Success()
end)

lib.callback.register("hype-addictions:server:call-hangup", function(source, id)
    local call = ownCall(source, id)
    if not call then return Success() end
    finish(call, call.state == "ringing" and call.callee == source and "declined" or "ended")
    return Success()
end)

local function drop(source)
    local id = inCall[source]
    if id and calls[id] then finish(calls[id], "lost") end
end

AddEventHandler("hype-addictions:server:phone-lost", drop)
AddEventHandler("hype-core:server:player-unloaded", drop)
AddEventHandler("playerDropped", function()
    drop(source)
end)

if Config.Debug then
    RegisterCommand("addictions_testcall", function(source)
        if not source or source == 0 or inCall[source] then return end

        local sim, serial = GetPhoneSim(source), GetPhoneSerial(source)
        if not sim then
            for _, entry in ipairs(exports['hype-core']:GetItemSlots(source, GetSettings("dealers").phone.item) or {}) do
                local metadata = entry.metadata or {}
                if metadata.sim and (tonumber(metadata.battery) or 0) > 0 then
                    sim, serial = metadata.sim, metadata.serial
                    break
                end
            end
        end
        if not sim then return Notify(source, locale("error_no_sim"), "error") end

        nextId = nextId + 1
        local call = {
            id = nextId, caller = TEST_LINE, callee = source, calleeSerial = serial,
            callerNumber = TEST_NUMBER, calleeNumber = sim, state = "ringing",
        }
        calls[call.id] = call
        inCall[source] = call.id

        TriggerClientEvent("hype-addictions:client:call-incoming", source, { id = call.id, number = TEST_NUMBER })
        SetTimeout(RING_SECONDS * 1000, function()
            if calls[call.id] == call and call.state == "ringing" then finish(call, "missed") end
        end)
    end, false)
end
