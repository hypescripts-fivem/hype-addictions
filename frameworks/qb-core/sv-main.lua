---@diagnostic disable: duplicate-set-field
if Framework.Name ~= "qb-core" then return end

local QBCore <const> = exports["qb-core"]:GetCoreObject()

--- Converts the "money" account name to qb's "cash".
---@param account string
---@return string
local function toFrameworkAccount(account)
    return account == "money" and "cash" or account
end

--- Returns the qb player object.
---@param playerId number The player's server id.
---@return table? player
function Framework.Server.GetPlayer(playerId)
    return QBCore.Functions.GetPlayer(playerId)
end

--- Whether the player may use admin features.
---@param playerId number The player's server id.
---@return boolean
function Framework.Server.IsAdmin(playerId)
    return IsPlayerAceAllowed(tostring(playerId), "command") == true
end

--- Returns the unique character identifier of a player.
---@param playerId number The player's server id.
---@return string? identifier The citizenid, or nil when the player is not loaded.
function Framework.Server.GetPlayerIdentifier(playerId)
    local Player = QBCore.Functions.GetPlayer(playerId)
    return Player and Player.PlayerData.citizenid or nil
end

--- Returns the character name of a player.
---@param playerId number The player's server id.
---@return string? name
function Framework.Server.GetCharacterName(playerId)
    local Player = QBCore.Functions.GetPlayer(playerId)
    local info = Player and Player.PlayerData.charinfo
    if not info or not info.firstname or not info.lastname then return nil end
    return ("%s %s"):format(info.firstname, info.lastname)
end

--- Returns the job of a player.
---@param playerId number The player's server id.
---@return { name: string, label: string, grade: { name: string, level: number }, isBoss: boolean, onDuty: boolean }?
function Framework.Server.GetPlayerJob(playerId)
    local Player = QBCore.Functions.GetPlayer(playerId)
    local job = Player and Player.PlayerData.job
    if not job or not job.grade then return nil end

    return {
        name = job.name,
        label = job.label,
        grade = { name = job.grade.name, level = job.grade.level },
        isBoss = job.isboss,
        onDuty = job.onduty,
    }
end

--- Returns the balance of a money account ("cash", "bank", ...).
---@param playerId number The player's server id.
---@param account string The account name.
---@return number
function Framework.Server.GetPlayerMoney(playerId, account)
    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player then return 0 end
    return Player.Functions.GetMoney(toFrameworkAccount(account)) or 0
end

--- Adds money to an account.
---@param playerId number The player's server id.
---@param account string The account name.
---@param amount number
---@return boolean success
function Framework.Server.AddPlayerMoney(playerId, account, amount)
    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player then return false end
    return Player.Functions.AddMoney(toFrameworkAccount(account), amount) ~= false
end

--- Removes money from an account; fails when the balance is too low.
---@param playerId number The player's server id.
---@param account string The account name.
---@param amount number
---@return boolean success
function Framework.Server.RemovePlayerMoney(playerId, account, amount)
    local Player = QBCore.Functions.GetPlayer(playerId)
    if not Player then return false end
    if amount > Framework.Server.GetPlayerMoney(playerId, account) then return false end
    return Player.Functions.RemoveMoney(toFrameworkAccount(account), amount) ~= false
end

--- Registers a usable item. The callback gets the item with `slot` and `metadata` filled in.
---@param itemName string
---@param cb fun(playerId: number, item: table)
---@return nil
function Framework.Server.RegisterUsableItem(itemName, cb)
    QBCore.Functions.CreateUseableItem(itemName, function(playerId, item, itemData)
        itemData = itemData or item
        itemData.metadata = itemData.metadata or itemData.info or {}
        itemData.slot = itemData.id or itemData.slot
        cb(playerId, itemData)
    end)
end

local function onPlayerLoaded()
    local playerId = source
    Wait(1500)
    TriggerEvent("hype-addictions:server:player-loaded", playerId)
end

local function onPlayerUnload(playerId)
    TriggerEvent("hype-addictions:server:player-unloaded", playerId)
end

local function onPlayerDropped()
    TriggerEvent("hype-addictions:server:player-unloaded", source)
end

RegisterNetEvent("QBCore:Server:OnPlayerLoaded", onPlayerLoaded)
AddEventHandler("QBCore:Server:OnPlayerUnload", onPlayerUnload)
AddEventHandler("playerDropped", onPlayerDropped)
