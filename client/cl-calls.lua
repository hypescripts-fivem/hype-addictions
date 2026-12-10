local currentCall = nil

---@param data any
---@return boolean
local function isCurrentCall(data)
    return currentCall ~= nil and type(data) == "table" and data.id == currentCall.id
end

--- Awaits a call server callback, answering { success = false } when it returns nothing.
---@param name string Server callback name without the "hype-addictions:server:" prefix.
---@return table response
local function awaitCallCallback(name, ...)
    return lib.callback.await("hype-addictions:server:" .. name, false, ...) or { success = false }
end

---@return table? call A copy of the current call for the NUI, nil when not in a call.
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

---@return boolean
function IsInPhoneCall()
    return currentCall ~= nil and currentCall.state == "active"
end

---@param id any
---@param number string
---@return nil
function SetOutgoingCall(id, number)
    currentCall = { id = id, role = "out", number = number, state = "ringing" }
end

local function onCallIncoming(data)
    if GetInvokingResource() then return end
    if type(data) ~= "table" then return end

    currentCall = { id = data.id, role = "in", number = data.number or "", state = "ringing" }
    NuiMessage("phone:call-incoming", currentCall)

    if not IsPhoneOpen() then Notify(locale("notify_call_incoming", currentCall.number), "inform") end
end

local function onCallActive(data)
    if GetInvokingResource() then return end
    if not isCurrentCall(data) then return end

    currentCall.state = "active"
    currentCall.startedAt = GetGameTimer()
    NuiMessage("phone:call-active", { id = data.id })
    if IsPhoneOpen() then SetPhoneAnim("call") end
end

local function onCallEnded(data)
    if GetInvokingResource() then return end
    if not isCurrentCall(data) then return end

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
end

local function onCallPeerMuted(data)
    if GetInvokingResource() then return end
    if type(data) ~= "table" or type(data.player) ~= "number" then return end

    pcall(Modules.Client.Voice.SetCallPeerMuted, data.player, data.muted == true, not data.ended)
end

local function onCallHold(data)
    if GetInvokingResource() then return end
    if not isCurrentCall(data) then return end

    currentCall.held = data.held == true
    currentCall.heldByMe = data.held == true and data.mine == true
    NuiMessage("phone:call-hold", { id = data.id, held = currentCall.held, mine = currentCall.heldByMe })
end

local function onNuiCallHold(data, cb)
    cb(awaitCallCallback("call-hold", data and data.id, data and data.held == true))
end

local function onNuiCallMute(data, cb)
    cb(awaitCallCallback("call-mute", data and data.id, data and data.muted == true))
end

local function onNuiCallSpeaker(data, cb)
    cb(awaitCallCallback("call-speaker", data and data.id, data and data.on == true))
end

local function onNuiCallAnswer(data, cb)
    cb(awaitCallCallback("call-answer", data and data.id))
end

local function onNuiCallDecline(data, cb)
    cb(awaitCallCallback("call-decline", data and data.id))
end

local function onNuiCallHangup(data, cb)
    cb(awaitCallCallback("call-hangup", data and data.id))
end

local function onPlayerUnloaded()
    currentCall = nil
end

RegisterNetEvent("hype-addictions:client:call-incoming", onCallIncoming)
RegisterNetEvent("hype-addictions:client:call-active", onCallActive)
RegisterNetEvent("hype-addictions:client:call-ended", onCallEnded)
RegisterNetEvent("hype-addictions:client:call-peer-muted", onCallPeerMuted)
RegisterNetEvent("hype-addictions:client:call-hold", onCallHold)

RegisterNUICallback("phone:call-hold", onNuiCallHold)
RegisterNUICallback("phone:call-mute", onNuiCallMute)
RegisterNUICallback("phone:call-speaker", onNuiCallSpeaker)
RegisterNUICallback("phone:call-answer", onNuiCallAnswer)
RegisterNUICallback("phone:call-decline", onNuiCallDecline)
RegisterNUICallback("phone:call-hangup", onNuiCallHangup)

AddEventHandler("hype-addictions:client:player-unloaded", onPlayerUnloaded)
