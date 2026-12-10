local GESTURES <const> = "gestures@m@standing@casual"

local built = { peds = {}, zones = {}, points = {} }
local generation = 0
local textShown = false
local dialogOpen = false
local cam = nil

function IsNpcDialogOpen()
    return dialogOpen
end

local function gesture(entity, clip)
    if not entity or not DoesEntityExist(entity) then return end
    CreateThread(function()
        if not pcall(lib.requestAnimDict, GESTURES, 2000) then return end
        TaskPlayAnim(entity, GESTURES, clip, 4.0, -4.0, -1, 48, 0.0, false, false, false)
    end)
end

local function nearestPed()
    local here = GetEntityCoords(cache.ped)
    local best, bestDistance
    for _, ped in ipairs(built.peds) do
        if DoesEntityExist(ped) then
            local distance = #(GetEntityCoords(ped) - here)
            if not bestDistance or distance < bestDistance then best, bestDistance = ped, distance end
        end
    end
    if bestDistance and bestDistance < 6.0 then return best end
end

local function closeDialog()
    if cam then
        RenderScriptCams(false, true, 500, true, true)
        DestroyCam(cam, false)
        cam = nil
    end

    if dialogOpen then
        dialogOpen = false
        SetNuiFocus(false, false)
        NuiMessage("npc:close", {})
    end
end

local function talk()
    if dialogOpen or IsMeetOpen() or IsShopOpen() or IsAdminOpen() then return end
    ClosePhone(true)

    local response = lib.callback.await("hype-addictions:server:chat-npc-talk", false)
    if not response or not response.success then
        return Notify(response and response.error or locale("error_generic"), "error")
    end

    if textShown then
        exports['hype-core']:HideTextUI()
        textShown = false
    end

    dialogOpen = true
    local ped = nearestPed()

    if ped then
        TaskTurnPedToFaceEntity(cache.ped, ped, 1000)
        TaskTurnPedToFaceEntity(ped, cache.ped, 1000)
        gesture(ped, "gesture_hello")

        local from = GetOffsetFromEntityInWorldCoords(cache.ped, 0.45, -0.9, 0.65)
        local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
        cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", from.x, from.y, from.z, 0.0, 0.0, 0.0, 45.0, false, 0)
        PointCamAtCoord(cam, head.x, head.y, head.z)
        SetCamActive(cam, true)
        RenderScriptCams(true, true, 500, true, true)
    end

    SetNuiFocus(true, true)
    NuiMessage("npc:open", response.data)
end

RegisterNUICallback("npc:option", function(data, cb)
    if not dialogOpen then return cb({ success = false }) end

    local option = type(data) == "table" and data.id or nil
    local response = lib.callback.await("hype-addictions:server:chat-npc-option", false, option) or { success = false }
    local ped = nearestPed()

    if response.success and response.data then
        if option == "buy" and response.data.code then
            gesture(ped, "gesture_pleased")
        elseif option == "leave" then
            gesture(ped, "gesture_displeased")
        else
            gesture(ped, "gesture_shrug_soft")
        end
    end

    cb(response)

    if option == "leave" then
        if response.success then Wait(1500) end
        closeDialog()
    end
end)

RegisterNUICallback("npc:close", function(_, cb)
    closeDialog()
    cb({ success = true })
end)

local function clearNpcs()
    local core = exports['hype-core']
    for _, ped in ipairs(built.peds) do core:RemovePed(ped) end
    for _, zone in ipairs(built.zones) do core:RemoveZone(zone) end
    built = { peds = {}, zones = {}, points = {} }

    if textShown then
        core:HideTextUI()
        textShown = false
    end
end

local function buildNpcs(gen)
    local cfg = GetSettings("chat")
    if not cfg or not cfg.enabled or not cfg.referral or not cfg.referral.enabled then return end

    local core = exports['hype-core']
    local target = UseTarget()
    local distance = tonumber(GetSettings("general").interaction.distance) or 2.0
    local name = locale("chat_npc_name")

    for index, location in ipairs(cfg.referral.locations or {}) do
        local coords = vec4(location.x + 0.0, location.y + 0.0, location.z + 0.0, (location.w or 0) + 0.0)

        if cfg.referral.ped and cfg.referral.ped ~= "" then
            local ped = core:CreateFreezedPed(cfg.referral.ped, vec4(coords.x, coords.y, coords.z - 1.0, coords.w))
            if generation ~= gen then
                if ped then core:RemovePed(ped) end
                return
            end
            if ped then
                built.peds[#built.peds + 1] = ped
                TaskStartScenarioInPlace(ped, "WORLD_HUMAN_SMOKING", 0, true)
            end
        end

        if target then
            local zone = ("hype-addictions:chat-npc:%d"):format(index)
            core:AddBoxZone(zone, coords.xyz, vec3(1.5, 1.5, 2.0), coords.w, {
                {
                    name = zone,
                    label = locale("target_chat_npc", name),
                    icon = "fas fa-user-secret",
                    distance = distance,
                    onSelect = talk,
                },
            })
            built.zones[#built.zones + 1] = zone
        else
            built.points[#built.points + 1] = coords.xyz
        end
    end
end

local function rebuild()
    generation = generation + 1
    local gen = generation
    closeDialog()
    clearNpcs()
    buildNpcs(gen)
end

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "chat" or section == "general" then rebuild() end
end)

CreateThread(function()
    while true do
        local sleep = 1000
        local near = false

        if #built.points > 0 and not dialogOpen and not IsPhoneOpen() and not IsInSession() then
            local here = GetEntityCoords(cache.ped)
            local distance = tonumber(GetSettings("general").interaction.distance) or 2.0
            for _, point in ipairs(built.points) do
                local gap = #(here - point)
                if gap <= distance then near = true break end
                if gap < 10.0 then sleep = 250 end
            end
        end

        local core = exports['hype-core']
        if near then
            sleep = 0
            if not textShown then
                core:ShowTextUI(locale("textui_chat_npc", GetSettings("general").keys.puff.label, locale("chat_npc_name")))
                textShown = true
            end
            if IsControlJustPressed(0, GetSettings("general").keys.puff.control) then talk() end
        elseif textShown then
            core:HideTextUI()
            textShown = false
        end

        Wait(sleep)
    end
end)

CreateThread(function()
    Wait(5000)
    if generation == 0 then rebuild() end
end)

local CHAT_ACTIONS <const> = {
    state = "chat-state",
    register = "chat-register",
    discover = "chat-discover",
    ["room-create"] = "chat-room-create",
    ["room-join"] = "chat-room-join",
    ["room-leave"] = "chat-room-leave",
    ["room-kick"] = "chat-room-kick",
    ["room-members"] = "chat-room-members",
    history = "chat-history",
    read = "chat-read",
    send = "chat-send",
    listings = "chat-listings",
    ["listing-create"] = "chat-listing-create",
    ["listing-delete"] = "chat-listing-delete",
}

RegisterNUICallback("chat:request", function(data, cb)
    local name = type(data) == "table" and CHAT_ACTIONS[data.action]
    if not name or not IsPhoneOpen() then return cb({ success = false, error = locale("error_invalid_action") }) end

    if data.action == "send" and GetSignalBars() == 0 then return cb({ success = false, error = locale("error_no_service") }) end

    local args = type(data.args) == "table" and data.args or {}
    local response = lib.callback.await("hype-addictions:server:" .. name, false, args[1], args[2], args[3])
    if type(response) ~= "table" then response = { success = response == true } end
    cb(response)
end)

RegisterNUICallback("chat:waypoint", function(data, cb)
    local x, y = tonumber(data and data.x), tonumber(data and data.y)
    if x and y then SetNewWaypoint(x + 0.0, y + 0.0) end
    cb({ success = x ~= nil and y ~= nil })
end)

RegisterNetEvent("hype-addictions:client:chat-message", function(data)
    if IsPhoneOpen() then NuiMessage("phone:chat-message", data) end
end)

RegisterNetEvent("hype-addictions:client:chat-receipt", function(data)
    if IsPhoneOpen() then NuiMessage("phone:chat-receipt", data) end
end)

RegisterNetEvent("hype-addictions:client:chat-room-removed", function(id)
    if IsPhoneOpen() then NuiMessage("phone:chat-room-removed", { id = id }) end
end)

AddEventHandler("hype-core:client:player-unloaded", closeDialog)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if cam then RenderScriptCams(false, false, 0, true, true) end
    if dialogOpen then SetNuiFocus(false, false) end
    clearNpcs()
end)
