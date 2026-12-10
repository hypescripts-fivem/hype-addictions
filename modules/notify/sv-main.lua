--- Sends a notification to a player through the client notify module.
---@param playerId number The player's server id.
---@param title string
---@param message string
---@param time number? Duration in milliseconds.
---@param notifyType string? "success" | "error" | "inform" | "warning"
---@return nil
function Modules.Server.Notify.SendNotify(playerId, title, message, time, notifyType)
    TriggerClientEvent("hype-addictions:client:notify", playerId, title, message, time, notifyType)
end
