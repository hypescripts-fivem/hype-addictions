--- Whether a player stands within `maxDistance` of the coords.
---@param playerId number The player's server id.
---@param coords vector3|table
---@param maxDistance number
---@return boolean
function IsPlayerNearCoords(playerId, coords, maxDistance)
    local ped = GetPlayerPed(playerId)
    if not ped or ped == 0 then return false end

    return #(GetEntityCoords(ped) - vector3(coords.x, coords.y, coords.z)) <= maxDistance
end

--- Returns the in-game time synced by the weather resource (GlobalState.currentTime, e.g. qbx_weathersync),
--- or nil when none is running.
---@return { hour: number, minute: number }?
function GetGameTime()
    local time = GlobalState.currentTime
    if type(time) ~= "table" or type(time.hour) ~= "number" or type(time.minute) ~= "number" then return nil end

    return { hour = time.hour, minute = time.minute }
end

--- Formats a player for a log line: name, server id, character identifier, license and Discord mention.
---@param playerId number The player's server id.
---@return string
function FormatPlayerForLog(playerId)
    local license = GetPlayerIdentifierByType(playerId, "license")
    local discord = GetPlayerIdentifierByType(playerId, "discord")
    local parts = {
        ("%s (ID: %s)"):format(Framework.Server.GetCharacterName(playerId) or GetPlayerName(playerId) or "Unknown", playerId),
        Framework.Server.GetPlayerIdentifier(playerId) or "no-character",
    }

    if license then parts[#parts + 1] = license end
    if discord then parts[#parts + 1] = ("discord: <@%s>"):format((discord:gsub("discord:", ""))) end

    return table.concat(parts, " | ")
end
