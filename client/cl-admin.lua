local adminOpen = false

function IsAdminOpen()
    return adminOpen
end

RegisterNetEvent("hype-addictions:client:open-admin", function()
    ClosePhone(true)
    adminOpen = true
    SetNuiFocus(true, true)
    NuiMessage("admin:open", {})
end)

AddEventHandler("hype-addictions:client:ui-closed", function()
    adminOpen = false
    StopPreview()
end)

local bridges <const> = {
    ["admin:overview"] = "admin-overview",
    ["admin:players"] = "admin-players",
    ["admin:player-action"] = "admin-player-action",
    ["admin:settings"] = "admin-settings",
    ["admin:save-settings"] = "admin-save-settings",
    ["admin:reset-settings"] = "admin-reset-settings",
    ["admin:chat-list"] = "admin-chat-list",
    ["admin:chat-delete"] = "admin-chat-delete",
}

for nuiName, serverName in pairs(bridges) do
    RegisterNUICallback(nuiName, function(data, cb)
        if not adminOpen then return cb({ success = false, error = locale("error_no_permission") }) end

        local response = lib.callback.await("hype-addictions:server:" .. serverName, false, data)
        cb(response or { success = false, error = locale("error_generic") })
    end)
end

RegisterNUICallback("admin:my-position", function(_, cb)
    local coords = GetEntityCoords(cache.ped)
    cb({ success = true, data = { x = coords.x, y = coords.y, z = coords.z, w = GetEntityHeading(cache.ped) } })
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if adminOpen then SetNuiFocus(false, false) end
end)
