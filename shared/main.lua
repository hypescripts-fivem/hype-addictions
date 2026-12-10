lib.locale()

Config = require "config.config"

local DEFAULT_SOURCES <const> = {
    general = function() return Config.General end,
    substances = function() return require "config.substances" end,
    products = function() return require "config.products" end,
    medicines = function() return require "config.medicines" end,
    shops = function() return require "config.shops" end,
    dealers = function() return require "config.dealers" end,
    chat = function() return require "config.chat" end,
}

SettingsSections = { "general", "substances", "products", "medicines", "shops", "dealers", "chat" }

---@param section string
---@return boolean
function IsSettingsSection(section)
    return DEFAULT_SOURCES[section] ~= nil
end

--- Returns a fresh copy of the config file defaults of a settings section.
---@param section SettingsSection
---@return table
function LoadDefaultSettings(section)
    return lib.table.deepclone(DEFAULT_SOURCES[section]())
end
