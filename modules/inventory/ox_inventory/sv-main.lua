---@diagnostic disable: duplicate-set-field
if Modules.Server.Inventory.Name ~= "ox_inventory" then return end

local ox <const> = exports.ox_inventory

--- Whether a player has at least `count` of an item.
---@param playerId number The player's server id.
---@param item string The item name.
---@param count number?
---@return boolean
function Modules.Server.Inventory.HasItem(playerId, item, count)
    return (ox:GetItemCount(playerId, item) or 0) >= (count or 1)
end

--- Whether a player has room for the items.
---@param playerId number The player's server id.
---@param item string The item name.
---@param count number
---@return boolean
function Modules.Server.Inventory.CanCarryItem(playerId, item, count)
    return ox:CanCarryItem(playerId, item, count) == true
end

--- Adds items to a player.
---@param playerId number The player's server id.
---@param item string The item name.
---@param count number
---@param metadata table?
---@return boolean success
function Modules.Server.Inventory.AddItem(playerId, item, count, metadata)
    return ox:AddItem(playerId, item, count, metadata) == true
end

--- Removes items from a player, from a specific slot when given.
---@param playerId number The player's server id.
---@param item string The item name.
---@param count number
---@param slot integer?
---@return boolean success
function Modules.Server.Inventory.RemoveItem(playerId, item, count, slot)
    return ox:RemoveItem(playerId, item, count, nil, slot) == true
end

--- Returns every slot of a player that holds the item, sorted by slot.
---@param playerId number The player's server id.
---@param item string The item name.
---@return ItemSlot[]
function Modules.Server.Inventory.GetItemSlots(playerId, item)
    local list = {}

    for _, entry in pairs(ox:Search(playerId, "slots", item) or {}) do
        list[#list + 1] = { slot = entry.slot, count = entry.count, metadata = entry.metadata or {} }
    end

    table.sort(list, function(a, b) return a.slot < b.slot end)
    return list
end

--- Writes the metadata of a player's slot.
---@param playerId number The player's server id.
---@param slot integer
---@param metadata table
---@return boolean success
function Modules.Server.Inventory.SetItemMetadata(playerId, slot, metadata)
    ox:SetMetadata(playerId, slot, metadata)
    return true
end
