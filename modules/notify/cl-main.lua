local Config <const> = require "config.config"

local PROVIDERS <const> = { "okokNotify", "ps-ui", "ox_lib" }

local TYPES <const> = {
    okokNotify = { inform = "info" },
    ["ps-ui"] = { inform = "primary" },
}

--- Returns the notification resource to use, honouring Config.Notifications. Falls back to ox_lib,
--- which is always running as a dependency.
---@return string resource
local function getProvider()
    if Config.Notifications ~= "auto" then return Config.Notifications end

    for _, name in ipairs(PROVIDERS) do
        if GetResourceState(name) == "started" then return name end
    end

    return "ox_lib"
end

--- Sends a notification to the local player. Supports okokNotify, ps-ui and ox_lib.
---@param title string
---@param message string
---@param time number? Duration in milliseconds, 5000 by default.
---@param notifyType string? "success" | "error" | "inform" | "warning", "inform" by default.
---@return nil
function Modules.Client.Notify.SendNotify(title, message, time, notifyType)
    local resource = getProvider()
    local typeMap = TYPES[resource]
    time = time or 5000
    notifyType = notifyType or "inform"
    notifyType = typeMap and typeMap[notifyType] or notifyType

    if resource == "okokNotify" then
        exports["okokNotify"]:Alert(title, message, time, notifyType)
    elseif resource == "ps-ui" then
        exports["ps-ui"]:Notify(message, notifyType, time)
    else
        lib.notify({ title = title, description = message, type = notifyType, duration = time })
    end
end

local function onNotify(title, message, time, notifyType)
    if GetInvokingResource() then return end
    Modules.Client.Notify.SendNotify(title, message, time, notifyType)
end

RegisterNetEvent("hype-addictions:client:notify", onNotify)
