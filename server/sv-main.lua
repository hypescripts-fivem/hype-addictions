function Fail(message)
    Debug("warning", "request failed: %s", message)
    return { success = false, error = message }
end

function Success(data)
    return { success = true, data = data }
end

function Notify(playerId, message, type, duration)
    exports['hype-core']:SendNotify(playerId, locale("notify_title"), message, duration or 5000, type or "inform")
end

CreateThread(function()
    initSQL()
    MigrateStateSchema()
    LoadSettings()
    LoadOnlinePlayers()
    TriggerEvent("hype-addictions:server:ready")
    Debug("success", "hype-addictions is ready")
end)
