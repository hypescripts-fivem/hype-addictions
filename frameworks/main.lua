local Config <const> = require "config.config"

Framework = {
    Name = nil,
    Server = {},
    Client = {},
}

local SUPPORTED <const> = { "qbx_core", "qb-core", "es_extended" }

--- Resolves the active framework from Config.Framework, auto detecting it when set to "auto".
--- qbx_core is checked before qb-core because it also provides the qb-core resource name.
---@return "qbx_core"|"qb-core"|"es_extended"|nil name
local function detectFramework()
    for _, name in ipairs(SUPPORTED) do
        if Config.Framework == name then return name end
    end

    for _, name in ipairs(SUPPORTED) do
        local state = GetResourceState(name)
        if state == "started" or state == "starting" then return name end
    end
end

Framework.Name = detectFramework()

assert(Framework.Name, ("[hype-addictions] No supported framework found (Config.Framework = %s). Supported: %s"):format(Config.Framework, table.concat(SUPPORTED, ", ")))

Debug("info", "Framework detected: %s", Framework.Name)
