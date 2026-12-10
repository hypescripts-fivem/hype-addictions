--- Mutes or unmutes the other side of a phone call (pma-voice). saltychat handles this itself.
---@param serverId number The other player's server id.
---@param muted boolean
---@param inCall boolean Whether the call is still running.
---@return boolean handled
function Modules.Client.Voice.SetCallPeerMuted(serverId, muted, inCall)
    if GetResourceState("pma-voice") ~= "started" then return false end

    local voice = exports["pma-voice"]
    local isMuted = voice:isPlayerMuted(serverId) == true
    if muted ~= isMuted then voice:toggleMutePlayer(serverId) end

    if not muted and inCall then
        MumbleSetVolumeOverrideByServerId(serverId, (tonumber(voice:getCallVolume()) or 60) / 100)
    end

    return true
end
