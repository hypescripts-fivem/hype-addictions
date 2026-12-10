---@diagnostic disable: duplicate-set-field
if Framework.Name ~= "es_extended" then return end

local ESX <const> = exports.es_extended:getSharedObject()

--- Converts the "cash" account name to ESX's "money".
---@param account string
---@return string
local function toFrameworkAccount(account)
    return account == "cash" and "money" or account
end

--- Returns the ESX player object.
---@param playerId number The player's server id.
---@return table? player
function Framework.Server.GetPlayer(playerId)
    return ESX.GetPlayerFromId(playerId)
end

--- Whether the player may use admin features.
---@param playerId number The player's server id.
---@return boolean
function Framework.Server.IsAdmin(playerId)
    return IsPlayerAceAllowed(tostring(playerId), "command") == true
end

--- Returns the unique character identifier of a player.
---@param playerId number The player's server id.
---@return string? identifier The ESX identifier, or nil when the player is not loaded.
function Framework.Server.GetPlayerIdentifier(playerId)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    return xPlayer and xPlayer.getIdentifier() or nil
end

--- Returns the character name of a player.
---@param playerId number The player's server id.
---@return string? name
function Framework.Server.GetCharacterName(playerId)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    return xPlayer and xPlayer.getName() or nil
end

--- Returns the job of a player. ESX has no duty system, so onDuty is true unless the job says otherwise.
---@param playerId number The player's server id.
---@return { name: string, label: string, grade: { name: string, level: number }, isBoss: boolean, onDuty: boolean }?
function Framework.Server.GetPlayerJob(playerId)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    local job = xPlayer and xPlayer.job
    if not job or not job.grade then return nil end

    return {
        name = job.name,
        label = job.label,
        grade = { name = job.grade_name, level = job.grade },
        isBoss = job.grade_name == "boss",
        onDuty = job.onDuty ~= false,
    }
end

--- Returns the balance of a money account ("money", "bank", "black_money", ...).
---@param playerId number The player's server id.
---@param account string The account name.
---@return number
function Framework.Server.GetPlayerMoney(playerId, account)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    local data = xPlayer and xPlayer.getAccount(toFrameworkAccount(account))
    return data and data.money or 0
end

--- Adds money to an account.
---@param playerId number The player's server id.
---@param account string The account name.
---@param amount number
---@return boolean success
function Framework.Server.AddPlayerMoney(playerId, account, amount)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    if not xPlayer then return false end
    xPlayer.addAccountMoney(toFrameworkAccount(account), amount)
    return true
end

--- Removes money from an account; fails when the balance is too low.
---@param playerId number The player's server id.
---@param account string The account name.
---@param amount number
---@return boolean success
function Framework.Server.RemovePlayerMoney(playerId, account, amount)
    local xPlayer = ESX.GetPlayerFromId(playerId)
    if not xPlayer then return false end
    if amount > Framework.Server.GetPlayerMoney(playerId, account) then return false end
    xPlayer.removeAccountMoney(toFrameworkAccount(account), amount)
    return true
end

--- Registers a usable item. The callback gets the item with `slot` and `metadata` filled in.
---@param itemName string
---@param cb fun(playerId: number, item: table)
---@return nil
function Framework.Server.RegisterUsableItem(itemName, cb)
    ESX.RegisterUsableItem(itemName, function(playerId, item, itemData)
        itemData = type(itemData) == "table" and itemData or type(item) == "table" and item or { name = itemName }
        itemData.metadata = itemData.metadata or itemData.info or {}
        itemData.slot = itemData.id or itemData.slot
        cb(playerId, itemData)
    end)
end

local function onPlayerLoaded(playerId)
    Wait(1500)
    TriggerEvent("hype-addictions:server:player-loaded", playerId)
end

local function onPlayerLogout(playerId)
    TriggerEvent("hype-addictions:server:player-unloaded", playerId)
end

local function onPlayerDropped()
    TriggerEvent("hype-addictions:server:player-unloaded", source)
end

AddEventHandler("esx:playerLoaded", onPlayerLoaded)
AddEventHandler("esx:playerLogout", onPlayerLogout)
AddEventHandler("playerDropped", onPlayerDropped)
