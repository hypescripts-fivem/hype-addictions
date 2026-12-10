Addictions = {}

---@param list table?
local function setAddictions(list)
    Addictions = type(list) == "table" and list or {}
    TriggerEvent("hype-addictions:state-changed")
end

---@param id string
---@return table? addiction
function GetAddiction(id)
    for _, addiction in ipairs(Addictions) do
        if addiction.id == id then return addiction end
    end
end

--- Sends a notification with the resource title to the local player.
---@param message string
---@param notifyType string? "inform" by default.
---@return nil
function Notify(message, notifyType)
    Modules.Client.Notify.SendNotify(locale("notify_title"), message, 5000, notifyType or "inform")
end

local function onStateReceived(list)
    if GetInvokingResource() then return end
    setAddictions(list)
end

local function loadInitialState()
    setAddictions(lib.callback.await("hype-addictions:server:get-state", false))
end

local function onPlayerUnloaded()
    StopSession(nil, true)
    setAddictions({})
end

RegisterNetEvent("hype-addictions:client:state", onStateReceived)
AddEventHandler("hype-addictions:client:player-unloaded", onPlayerUnloaded)

CreateThread(loadInitialState)
