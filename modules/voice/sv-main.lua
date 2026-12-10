local saltyCalls = {}

--- Puts a player into a phone call channel, or takes them out with channel 0.
--- Supports pma-voice and saltychat.
---@param playerId number The player's server id.
---@param channel number The call channel, 0 to leave.
---@return boolean handled False when no supported voice resource is running.
function Modules.Server.Voice.SetPlayerCall(playerId, channel)
    channel = tonumber(channel) or 0

    if GetResourceState("pma-voice") == "started" then
        exports["pma-voice"]:setPlayerCall(playerId, channel)
        return true
    end

    if GetResourceState("saltychat") == "started" then
        local current = saltyCalls[playerId]
        if current then
            exports.saltychat:RemovePlayerFromCall(current, playerId)
            saltyCalls[playerId] = nil
        end

        if channel ~= 0 then
            local name = ("hype-addictions-call-%d"):format(channel)
            exports.saltychat:AddPlayerToCall(name, playerId)
            saltyCalls[playerId] = name
        end

        return true
    end

    return false
end

local function onPlayerDropped()
    saltyCalls[source] = nil
end

AddEventHandler("playerDropped", onPlayerDropped)
