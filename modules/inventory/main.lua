local Config <const> = require "config.config"

---@class ItemSlot
---@field slot integer
---@field count integer
---@field metadata table

local SUPPORTED <const> = { "ox_inventory", "ps-inventory", "jpr-inventory", "qb-inventory" }

--- Resolves the active inventory from Config.Inventory, auto detecting it when set to "auto".
---@return string? name The inventory resource, or nil when none is supported.
local function detectInventory()
    for _, name in ipairs(SUPPORTED) do
        if Config.Inventory == name then return name end
    end

    for _, name in ipairs(SUPPORTED) do
        local state = GetResourceState(name)
        if state == "started" or state == "starting" then return name end
    end
end

Modules.Server.Inventory.Name = detectInventory()

assert(Modules.Server.Inventory.Name, ("[hype-addictions] No supported inventory found (Config.Inventory = %s). Supported: %s"):format(Config.Inventory, table.concat(SUPPORTED, ", ")))

Debug("info", "Inventory detected: %s", Modules.Server.Inventory.Name)
