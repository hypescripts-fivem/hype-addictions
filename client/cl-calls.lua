local currentCall = nil

function GetCurrentCall()
    if not currentCall then return nil end
    return {
        id = currentCall.id,
        role = currentCall.role,
        number = currentCall.number,
        state = currentCall.state,
        held = currentCall.held == true,
        heldByMe = currentCall.heldByMe == true,
        elapsed = currentCall.startedAt and math.floor((GetGameTimer() - currentCall.startedAt) / 1000) or 0,
    }
end

function IsInPhoneCall()
    return currentCall ~= nil and currentCall.state == "active"
end

function SetOutgoingCall(id, number)
    currentCall = { id = id, role = "out", number = number, state = "ringing" }
end

RegisterNetEvent("hype-addictions:client:call-incoming", function(data)
    if type(data) ~= "table" then return end
    currentCall = { id = data.id, role = "in", number = data.number or "", state = "ringing" }
    NuiMessage("phone:call-incoming", currentCall)

    if not IsPhoneOpen() then Notify(locale("notify_call_incoming", currentCall.number), "inform") end
end)

RegisterNetEvent("hype-addictions:client:call-active", function(data)
    if not currentCall or type(data) ~= "table" or data.id ~= currentCall.id then return end
    currentCall.state = "active"
    currentCall.startedAt = GetGameTimer()
    NuiMessage("phone:call-active", { id = data.id })
    if IsPhoneOpen() then SetPhoneAnim("call") end
end)

RegisterNetEvent("hype-addictions:client:call-ended", function(data)
    if not currentCall or type(data) ~= "table" or data.id ~= currentCall.id then return end
    local ended = currentCall
    currentCall = nil

    NuiMessage("phone:call-ended", { id = data.id, reason = data.reason })
    if IsPhoneOpen() then
        SetPhoneAnim("text")
    else
        StopAnimTask(cache.ped, "cellphone@", "cellphone_call_listen_base", 8.0)
    end
    if ended.role == "in" and data.reason == "no_answer" and ended.state == "ringing" then
        Notify(locale("notify_call_missed", ended.number), "error")
    end
end)

RegisterNetEvent("hype-addictions:client:call-peer-muted", function(data)
    if type(data) ~= "table" or type(data.player) ~= "number" then return end
    pcall(function() exports['hype-core']:SetCallPeerMuted(data.player, data.muted == true, not data.ended) end)
end)

RegisterNetEvent("hype-addictions:client:call-hold", function(data)
    if not currentCall or type(data) ~= "table" or data.id ~= currentCall.id then return end
    currentCall.held = data.held == true
    currentCall.heldByMe = data.held == true and data.mine == true
    NuiMessage("phone:call-hold", { id = data.id, held = currentCall.held, mine = currentCall.heldByMe })
end)

RegisterNUICallback("phone:call-hold", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:call-hold", false, data and data.id, data and data.held == true) or { success = false })
end)

RegisterNUICallback("phone:call-mute", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:call-mute", false, data and data.id, data and data.muted == true) or { success = false })
end)

RegisterNUICallback("phone:call-speaker", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:call-speaker", false, data and data.id, data and data.on == true) or { success = false })
end)

RegisterNUICallback("phone:call-answer", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:call-answer", false, data and data.id) or { success = false })
end)

RegisterNUICallback("phone:call-decline", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:call-decline", false, data and data.id) or { success = false })
end)

RegisterNUICallback("phone:call-hangup", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:call-hangup", false, data and data.id) or { success = false })
end)

AddEventHandler("hype-core:client:player-unloaded", function()
    currentCall = nil
end)
