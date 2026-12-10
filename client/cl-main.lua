Addictions = {}

function GetAddiction(id)
    for _, addiction in ipairs(Addictions) do
        if addiction.id == id then return addiction end
    end
end

function Notify(message, type)
    exports['hype-core']:SendNotify(locale("notify_title"), message, 5000, type or "inform")
end

local function setAddictions(list)
    Addictions = type(list) == "table" and list or {}
    TriggerEvent("hype-addictions:state-changed")
end

RegisterNetEvent("hype-addictions:client:state", setAddictions)

CreateThread(function()
    setAddictions(lib.callback.await("hype-addictions:server:get-state", false))
end)

AddEventHandler("hype-core:client:player-unloaded", function()
    StopSession(nil, true)
    setAddictions({})
end)
