---@diagnostic disable: duplicate-set-field
local INVENTORY_NAME <const> = Modules.Server.Inventory.Name
if INVENTORY_NAME ~= "qb-inventory" and INVENTORY_NAME ~= "ps-inventory" and INVENTORY_NAME ~= "jpr-inventory" then return end

-- qb-inventory, ps-inventory and jpr-inventory share the same exports and keep the items in the
-- qb player data, so one adapter serves all three. They only run on qb-core / qbx_core.
assert(Framework.Name ~= "es_extended", ("[hype-addictions] %s needs qb-core or qbx_core; use ox_inventory on ESX."):format(INVENTORY_NAME))

local inventory <const> = exports[INVENTORY_NAME]

--- Returns the item table of a player from the framework.
---@param playerId number The player's server id.
---@return table? player, table? items
local function getPlayerItems(playerId)
    local player = Framework.Server.GetPlayer(playerId)
    local data = player and player.PlayerData
    if not data or type(data.items) ~= "table" then return nil, nil end
    return player, data.items
end

--- Whether a player has at least `count` of an item.
---@param playerId number The player's server id.
---@param item string The item name.
---@param count number?
---@return boolean
function Modules.Server.Inventory.HasItem(playerId, item, count)
    return inventory:HasItem(playerId, item, count or 1) == true
end

--- Whether a player has room for the items.
---@param playerId number The player's server id.
---@param item string The item name.
---@param count number
---@return boolean
function Modules.Server.Inventory.CanCarryItem(playerId, item, count)
    return inventory:CanAddItem(playerId, item, count) == true
end

--- Adds items to a player.
---@param playerId number The player's server id.
---@param item string The item name.
---@param count number
---@param metadata table?
---@return boolean success
function Modules.Server.Inventory.AddItem(playerId, item, count, metadata)
    return inventory:AddItem(playerId, item, count, false, metadata, "hype-addictions") == true
end

--- Removes items from a player, from a specific slot when given.
---@param playerId number The player's server id.
---@param item string The item name.
---@param count number
---@param slot integer?
---@return boolean success
function Modules.Server.Inventory.RemoveItem(playerId, item, count, slot)
    return inventory:RemoveItem(playerId, item, count, slot or false, "hype-addictions") == true
end

--- Returns every slot of a player that holds the item, sorted by slot.
---@param playerId number The player's server id.
---@param item string The item name.
---@return ItemSlot[]
function Modules.Server.Inventory.GetItemSlots(playerId, item)
    local list = {}
    local _, items = getPlayerItems(playerId)

    for _, entry in pairs(items or {}) do
        if entry and entry.name == item then
            list[#list + 1] = { slot = entry.slot, count = entry.amount or entry.count or 1, metadata = entry.info or entry.metadata or {} }
        end
    end

    table.sort(list, function(a, b) return a.slot < b.slot end)
    return list
end

--- Writes the metadata (qb `info`) of a player's slot.
---@param playerId number The player's server id.
---@param slot integer
---@param metadata table
---@return boolean success
function Modules.Server.Inventory.SetItemMetadata(playerId, slot, metadata)
    local player, items = getPlayerItems(playerId)
    if not player or not items then return false end

    for key, entry in pairs(items) do
        if entry and entry.slot == slot then
            entry.info = metadata
            items[key] = entry
            player.Functions.SetPlayerData("items", items)
            return true
        end
    end

    return false
end
