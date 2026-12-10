--- Builds a failed callback response and logs it as a warning.
---@param message string
---@return { success: false, error: string }
function Fail(message)
    Debug("warning", "request failed: %s", message)
    return { success = false, error = message }
end

--- Builds a successful callback response.
---@param data any?
---@return { success: true, data: any }
function Success(data)
    return { success = true, data = data }
end

--- Sends a notification titled with this resource's name to a player.
---@param playerId number The player's server id.
---@param message string
---@param notifyType string? Defaults to "inform".
---@param duration number? Milliseconds, defaults to 5000.
function Notify(playerId, message, notifyType, duration)
    Modules.Server.Notify.SendNotify(playerId, locale("notify_title"), message, duration or 5000, notifyType or "inform")
end

local function startResource()
    InitSQL()
    MigrateStateSchema()
    LoadSettings()
    LoadOnlinePlayers()
    TriggerEvent("hype-addictions:server:ready")
    Debug("success", "hype-addictions is ready")
end

CreateThread(startResource)
