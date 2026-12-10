-- NUI callback name -> server callback name (prefixed with "hype-addictions:server:").
local SERVER_BRIDGES <const> = {
    ["admin:overview"] = "admin-overview",
    ["admin:players"] = "admin-players",
    ["admin:player-action"] = "admin-player-action",
    ["admin:settings"] = "admin-settings",
    ["admin:save-settings"] = "admin-save-settings",
    ["admin:reset-settings"] = "admin-reset-settings",
    ["admin:chat-list"] = "admin-chat-list",
    ["admin:chat-delete"] = "admin-chat-delete",
}

local adminOpen = false

---@return boolean
function IsAdminOpen()
    return adminOpen
end

local function onOpenAdmin()
    if GetInvokingResource() then return end

    ClosePhone(true)
    adminOpen = true
    SetNuiFocus(true, true)
    NuiMessage("admin:open", {})
end

local function onUiClosed()
    adminOpen = false
    StopPreview()
end

--- Forwards a NUI callback to its server callback while the admin panel is open.
---@param nuiName string
---@param serverName string
local function registerBridge(nuiName, serverName)
    RegisterNUICallback(nuiName, function(data, cb)
        if not adminOpen then return cb({ success = false, error = locale("error_no_permission") }) end

        local response = lib.callback.await("hype-addictions:server:" .. serverName, false, data)
        cb(response or { success = false, error = locale("error_generic") })
    end)
end

local function onMyPosition(_, cb)
    local coords = GetEntityCoords(cache.ped)
    cb({ success = true, data = { x = coords.x, y = coords.y, z = coords.z, w = GetEntityHeading(cache.ped) } })
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end
    if adminOpen then SetNuiFocus(false, false) end
end

RegisterNetEvent("hype-addictions:client:open-admin", onOpenAdmin)
AddEventHandler("hype-addictions:client:ui-closed", onUiClosed)

for nuiName, serverName in pairs(SERVER_BRIDGES) do
    registerBridge(nuiName, serverName)
end

RegisterNUICallback("admin:my-position", onMyPosition)

AddEventHandler("onResourceStop", onResourceStop)
