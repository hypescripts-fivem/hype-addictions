lib.locale()

Config = require "config.config"

local defaultSources <const> = {
    general = function() return Config.General end,
    substances = function() return require "config.substances" end,
    products = function() return require "config.products" end,
    medicines = function() return require "config.medicines" end,
    shops = function() return require "config.shops" end,
    dealers = function() return require "config.dealers" end,
    chat = function() return require "config.chat" end,
}

SettingsSections = { "general", "substances", "products", "medicines", "shops", "dealers", "chat" }

function IsSettingsSection(section)
    return defaultSources[section] ~= nil
end

function LoadDefaultSettings(section)
    return lib.table.deepclone(defaultSources[section]())
end
