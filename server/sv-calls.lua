local RING_SECONDS <const> = 20
local CHANNEL_BASE <const> = 7000

local TEST_NUMBER <const> = "555-0000"
local TEST_LINE <const> = 0

local SPEAKER_RADIUS <const> = 3.0

local listening = {}
local calls = {}
local inCall = {}
local nextId = 0

local function toDigits(number)
    return type(number) == "string" and number:gsub("%D", "") or ""
end

local function nextCallId()
    nextId = nextId + 1
    return nextId
end

--- Whether a call party is a real player that is still connected (the test line never is)
local function isReachable(player)
    return player ~= TEST_LINE and GetPlayerName(player) ~= nil
end

local function getPeer(call, player)
    return call.caller == player and call.callee or call.caller
end

local function ensureDurationColumn()
    if not pcall(MySQL.query.await, "SELECT duration FROM hype_addictions_phone_calls LIMIT 0") then
        pcall(MySQL.query.await, "ALTER TABLE hype_addictions_phone_calls ADD COLUMN duration INT NULL")
    end
end

local function findPhone(number)
    local open = GetOpenPhoneSources()
    for source, serial in pairs(open) do
        local sim = GetPhoneSim(source)
        if sim and toDigits(sim) == number then return source, serial, sim end
    end

    local item = GetSettings("dealers").phone.item
    for _, id in ipairs(GetPlayers()) do
        local source = tonumber(id)
        if source and not open[source] then
            for _, entry in ipairs(Modules.Server.Inventory.GetItemSlots(source, item) or {}) do
                local metadata = entry.metadata or {}
                if metadata.sim and toDigits(metadata.sim) == number and (tonumber(metadata.battery) or 0) > 0 then
                    return source, metadata.serial, metadata.sim
                end
            end
        end
    end
end

FindPhoneByNumber = findPhone

local function setVoice(source, channel)
    if source == TEST_LINE then return false end
    local ok, voice = pcall(function() return Modules.Server.Voice.SetPlayerCall(source, channel) end)
    return ok and voice == true
end

--- Tells each muted party's peer that the mute (and that of their speaker listeners) is over
local function clearMutes(call)
    for player in pairs(call.muted or {}) do
        local peer = getPeer(call, player)
        if isReachable(peer) then
            TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = player, muted = false, ended = true })
            for listener in pairs(call.speakers and call.speakers[player] or {}) do
                TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = listener, muted = false, ended = true })
            end
        end
    end
end

local function releaseListeners(call)
    for _, listeners in pairs(call.speakers or {}) do
        for listener in pairs(listeners) do
            listening[listener] = nil
            if not inCall[listener] then setVoice(listener, 0) end -- the listener may be on a call of their own by now
        end
    end
end

local function logCallEnd(call, reason, duration)
    if call.state == "active" then
        LogCall(call.callerSerial, call.calleeNumber, nil, "out_answered", duration)
        LogCall(call.calleeSerial, call.callerNumber, nil, "in_answered", duration)
    else
        LogCall(call.callerSerial, call.calleeNumber, nil, "no_answer")
        LogCall(call.calleeSerial, call.callerNumber, nil, reason == "declined" and "declined" or "missed")
    end
end

local function endCall(call, reason)
    if not calls[call.id] then return end
    calls[call.id] = nil
    inCall[call.caller], inCall[call.callee] = nil, nil

    local duration = call.startedAt and (os.time() - call.startedAt) or nil

    clearMutes(call)
    releaseListeners(call)
    if call.state == "active" then
        setVoice(call.caller, 0)
        setVoice(call.callee, 0)
    end

    logCallEnd(call, reason, duration)

    local text = call.state == "active" and "ended" or reason == "declined" and "declined" or "no_answer"
    for _, source in ipairs({ call.caller, call.callee }) do
        if isReachable(source) then TriggerClientEvent("hype-addictions:client:call-ended", source, { id = call.id, reason = text }) end
    end
end

--- Debug only: rings the test line, which answers after a short delay
local function startTestCall(source, callerSerial, callerSim)
    local call = {
        id = nextCallId(), caller = source, callee = TEST_LINE, callerSerial = callerSerial,
        callerNumber = callerSim or "", calleeNumber = TEST_NUMBER, state = "ringing",
    }
    calls[call.id] = call
    inCall[source] = call.id

    SetTimeout(math.random(2000, 3000), function()
        if calls[call.id] ~= call or call.state ~= "ringing" then return end
        if not GetPlayerName(source) then return endCall(call, "lost") end
        call.state = "active"
        call.startedAt = os.time()
        TriggerClientEvent("hype-addictions:client:call-active", source, { id = call.id })
    end)

    return Success({ call = call.id, number = TEST_NUMBER })
end

--- Starts a call from a player's open phone to a number.
---@param source number The caller's server id.
---@param number string The dialled number, digits only.
---@param shown string The number as the caller typed it, used for the call log.
---@return table response Success({ call, number }), Success({ busy }), Success({ unknown }) or Fail
function StartPlayerCall(source, number, shown)
    local callerSim = GetPhoneSim(source)
    local callerSerial = GetPhoneSerial(source)
    local stale = inCall[source] and calls[inCall[source]]
    if stale and stale.caller == source then
        endCall(stale, "ended")
    elseif inCall[source] then
        return Fail(locale("error_call_in_progress"))
    end

    if callerSim and toDigits(callerSim) == number then
        LogCall(callerSerial, shown, nil, "busy")
        return Success({ busy = true })
    end

    if Config.Debug and number == toDigits(TEST_NUMBER) then
        return startTestCall(source, callerSerial, callerSim)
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

    local call = {
        id = nextCallId(),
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
        if calls[call.id] and calls[call.id].state == "ringing" then endCall(call, "missed") end
    end)

    return Success({ call = call.id, number = call.calleeNumber })
end

local function getOwnCall(source, id)
    local call = calls[tonumber(id) or -1]
    if call and (call.caller == source or call.callee == source) then return call end
end

local function answerCall(source, id)
    local call = getOwnCall(source, id)
    if not call or call.callee ~= source or call.state ~= "ringing" then return Fail(locale("error_call_gone")) end

    local sim = GetPhoneSim(source)
    if not IsPhoneOpen(source) or not sim or toDigits(sim) ~= toDigits(call.calleeNumber) then
        return Fail(locale("error_call_wrong_phone"))
    end

    call.state = "active"
    call.startedAt = os.time()

    local channel = CHANNEL_BASE + call.id
    local voice = setVoice(call.caller, channel)
    setVoice(call.callee, channel)
    if not voice and call.caller ~= TEST_LINE then Debug("warning", "phone call %s has no voice: pma-voice or saltychat missing", call.id) end

    for _, player in ipairs({ call.caller, call.callee }) do
        if isReachable(player) then
            TriggerClientEvent("hype-addictions:client:call-active", player, { id = call.id })
        end
    end
    return Success()
end

local function muteCall(source, id, muted)
    local call = getOwnCall(source, id)
    if not call or call.state ~= "active" then return Fail(locale("error_call_gone")) end
    if call.heldBy then return Fail(locale("error_call_on_hold")) end

    muted = muted == true
    call.muted = call.muted or {}
    call.muted[source] = muted or nil

    local peer = getPeer(call, source)
    if isReachable(peer) then
        TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = source, muted = muted })
        for listener in pairs(call.speakers and call.speakers[source] or {}) do
            TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = listener, muted = muted })
        end
    end
    return Success({ muted = muted })
end

local function holdCall(source, id, held)
    local call = getOwnCall(source, id)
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
        if isReachable(player) then
            TriggerClientEvent("hype-addictions:client:call-hold", player, { id = call.id, held = held, mine = player == source })
        end
    end
    return Success({ held = held })
end

local function removeListener(call, owner, listener)
    local listeners = call.speakers and call.speakers[owner]
    if not listeners or not listeners[listener] then return end
    listeners[listener] = nil
    listening[listener] = nil
    if not inCall[listener] then setVoice(listener, 0) end -- don't cut a call the listener has since joined

    local peer = getPeer(call, owner)
    if call.muted and call.muted[owner] and isReachable(peer) then
        TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = listener, muted = false, ended = true })
    end
end

local function setSpeaker(source, id, on)
    local call = getOwnCall(source, id)
    if not call or call.state ~= "active" then return Fail(locale("error_call_gone")) end

    call.speakers = call.speakers or {}
    if on == true then
        call.speakers[source] = call.speakers[source] or {}
    elseif call.speakers[source] then
        for listener in pairs(call.speakers[source]) do removeListener(call, source, listener) end
        call.speakers[source] = nil
    end
    return Success({ on = call.speakers[source] ~= nil })
end

local function dropFarListeners(call, owner, listeners, ownerCoords)
    for listener in pairs(listeners) do
        local ped = GetPlayerPed(listener)
        if not ownerCoords or ped == 0 or #(GetEntityCoords(ped) - ownerCoords) > SPEAKER_RADIUS + 1.0 then
            removeListener(call, owner, listener)
        end
    end
end

local function canStartListening(call, listeners, player)
    return player ~= call.caller and player ~= call.callee and not listeners[player]
        and not inCall[player] and not listening[player]
end

local function addNearbyListeners(call, owner, listeners, ownerCoords)
    for _, id in ipairs(GetPlayers()) do
        local player = tonumber(id)
        if player and canStartListening(call, listeners, player) then
            local ped = GetPlayerPed(player)
            local busy = (tonumber(Player(player).state.callChannel) or 0) ~= 0
            if ped ~= 0 and not busy and #(GetEntityCoords(ped) - ownerCoords) <= SPEAKER_RADIUS then
                listeners[player] = true
                listening[player] = call.id
                if not call.heldBy then setVoice(player, CHANNEL_BASE + call.id) end

                local peer = getPeer(call, owner)
                if call.muted and call.muted[owner] and isReachable(peer) then
                    TriggerClientEvent("hype-addictions:client:call-peer-muted", peer, { id = call.id, player = player, muted = true })
                end
            end
        end
    end
end

local function updateSpeakers(call)
    for owner, listeners in pairs(call.speakers) do
        local ownerPed = GetPlayerPed(owner)
        local ownerCoords = ownerPed ~= 0 and GetEntityCoords(ownerPed) or nil

        dropFarListeners(call, owner, listeners, ownerCoords)
        if ownerCoords then addNearbyListeners(call, owner, listeners, ownerCoords) end
    end
end

local function runSpeakerLoop()
    while true do
        Wait(1000)

        for _, call in pairs(calls) do
            if call.state == "active" and call.speakers then updateSpeakers(call) end
        end
    end
end

local function getEndReason(call, source)
    return call.state == "ringing" and call.callee == source and "declined" or "ended"
end

local function declineCall(source, id)
    local call = getOwnCall(source, id)
    if not call then return Fail(locale("error_call_gone")) end
    endCall(call, getEndReason(call, source))
    return Success()
end

local function hangUpCall(source, id)
    local call = getOwnCall(source, id)
    if not call then return Success() end
    endCall(call, getEndReason(call, source))
    return Success()
end

--- Ends the player's call because their phone or character is gone (phone lost, unloaded, dropped).
---@param source number
function DropPlayerCall(source)
    local id = inCall[source]
    if id and calls[id] then endCall(calls[id], "lost") end
end

local function onPlayerDropped()
    DropPlayerCall(source)
end

AddEventHandler("hype-addictions:server:ready", ensureDurationColumn)

lib.callback.register("hype-addictions:server:call-answer", answerCall)
lib.callback.register("hype-addictions:server:call-mute", muteCall)
lib.callback.register("hype-addictions:server:call-hold", holdCall)
lib.callback.register("hype-addictions:server:call-speaker", setSpeaker)
lib.callback.register("hype-addictions:server:call-decline", declineCall)
lib.callback.register("hype-addictions:server:call-hangup", hangUpCall)

CreateThread(runSpeakerLoop)

AddEventHandler("hype-addictions:server:player-unloaded", DropPlayerCall)
AddEventHandler("playerDropped", onPlayerDropped)

if Config.Debug then
    --- Finds a SIM to ring: the open phone's, else the first charged phone with a SIM in the inventory
    local function findTestSim(source)
        local sim, serial = GetPhoneSim(source), GetPhoneSerial(source)
        if sim then return sim, serial end

        for _, entry in ipairs(Modules.Server.Inventory.GetItemSlots(source, GetSettings("dealers").phone.item) or {}) do
            local metadata = entry.metadata or {}
            if metadata.sim and (tonumber(metadata.battery) or 0) > 0 then
                return metadata.sim, metadata.serial
            end
        end
    end

    local function ringFromTestLine(source)
        if not source or source == 0 or inCall[source] then return end

        local sim, serial = findTestSim(source)
        if not sim then return Notify(source, locale("error_no_sim"), "error") end

        local call = {
            id = nextCallId(), caller = TEST_LINE, callee = source, calleeSerial = serial,
            callerNumber = TEST_NUMBER, calleeNumber = sim, state = "ringing",
        }
        calls[call.id] = call
        inCall[source] = call.id

        TriggerClientEvent("hype-addictions:client:call-incoming", source, { id = call.id, number = TEST_NUMBER })
        SetTimeout(RING_SECONDS * 1000, function()
            if calls[call.id] == call and call.state == "ringing" then endCall(call, "missed") end
        end)
    end

    RegisterCommand("addictions_testcall", ringFromTestLine, false)
end
