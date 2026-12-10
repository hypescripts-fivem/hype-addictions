local GESTURES <const> = "gestures@m@standing@casual"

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

local built = { peds = {}, zones = {}, points = {} }
local generation = 0
local textShown = false
local dialogOpen = false
local cam = nil

local function getInteractionDistance()
    return tonumber(GetSettings("general").interaction.distance) or 2.0
end

local function hideText()
    if not textShown then return end
    Modules.Client.TextUI.HideTextUI()
    textShown = false
end

local function playGesture(entity, clip)
    if not entity or not DoesEntityExist(entity) then return end
    CreateThread(function()
        if not pcall(lib.requestAnimDict, GESTURES, 2000) then return end
        TaskPlayAnim(entity, GESTURES, clip, 4.0, -4.0, -1, 48, 0.0, false, false, false)
    end)
end

local function getNearestPed()
    local here = GetEntityCoords(cache.ped)
    local peds = built.peds
    local best, bestDistance
    for i = 1, #peds do
        local ped = peds[i]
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

local function focusOnPed(ped)
    TaskTurnPedToFaceEntity(cache.ped, ped, 1000)
    TaskTurnPedToFaceEntity(ped, cache.ped, 1000)
    playGesture(ped, "gesture_hello")

    local from = GetOffsetFromEntityInWorldCoords(cache.ped, 0.45, -0.9, 0.65)
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", from.x, from.y, from.z, 0.0, 0.0, 0.0, 45.0, false, 0)
    PointCamAtCoord(cam, head.x, head.y, head.z)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 500, true, true)
end

local function talkToNpc()
    if dialogOpen or IsMeetOpen() or IsShopOpen() or IsAdminOpen() then return end
    ClosePhone(true)

    local response = lib.callback.await("hype-addictions:server:chat-npc-talk", false)
    if not response or not response.success then
        return Notify(response and response.error or locale("error_generic"), "error")
    end

    hideText()
    dialogOpen = true

    local ped = getNearestPed()
    if ped then focusOnPed(ped) end

    SetNuiFocus(true, true)
    NuiMessage("npc:open", response.data)
end

local function clearNpcs()
    for i = 1, #built.peds do RemoveFrozenPed(built.peds[i]) end
    for i = 1, #built.zones do Modules.Client.Target.RemoveZone(built.zones[i]) end
    built = { peds = {}, zones = {}, points = {} }

    hideText()
end

local function buildNpcs(gen)
    local cfg = GetSettings("chat")
    if not cfg or not cfg.enabled or not cfg.referral or not cfg.referral.enabled then return end

    local referral = cfg.referral
    local target = ShouldUseTarget()
    local distance = getInteractionDistance()
    local name = locale("chat_npc_name")

    for index, location in ipairs(referral.locations or {}) do
        local coords = vec4(location.x + 0.0, location.y + 0.0, location.z + 0.0, (location.w or 0) + 0.0)

        if referral.ped and referral.ped ~= "" then
            local ped = CreateFrozenPed(referral.ped, vec4(coords.x, coords.y, coords.z - 1.0, coords.w))
            if generation ~= gen then
                if ped then RemoveFrozenPed(ped) end
                return
            end
            if ped then
                built.peds[#built.peds + 1] = ped
                TaskStartScenarioInPlace(ped, "WORLD_HUMAN_SMOKING", 0, true)
            end
        end

        if target then
            local zone = ("hype-addictions:chat-npc:%d"):format(index)
            Modules.Client.Target.AddBoxZone(zone, coords.xyz, vec3(1.5, 1.5, 2.0), coords.w, {
                {
                    name = zone,
                    label = locale("target_chat_npc", name),
                    icon = "fas fa-user-secret",
                    distance = distance,
                    onSelect = talkToNpc,
                },
            })
            built.zones[#built.zones + 1] = zone
        else
            built.points[#built.points + 1] = coords.xyz
        end
    end
end

local function rebuildNpcs()
    generation = generation + 1
    local gen = generation
    closeDialog()
    clearNpcs()
    buildNpcs(gen)
end

---@return boolean near
---@return integer sleep
local function findNearPoint()
    local sleep = 1000
    local points = built.points
    if #points == 0 or dialogOpen or IsPhoneOpen() or IsInSession() then return false, sleep end

    local here = GetEntityCoords(cache.ped)
    local distance = getInteractionDistance()
    for i = 1, #points do
        local gap = #(here - points[i])
        if gap <= distance then return true, sleep end
        if gap < 10.0 then sleep = 250 end
    end
    return false, sleep
end

local function watchNpcPoints()
    while true do
        local near, sleep = findNearPoint()

        if near then
            sleep = 0
            local puff = GetSettings("general").keys.puff
            if not textShown then
                Modules.Client.TextUI.ShowTextUI(locale("textui_chat_npc", puff.label, locale("chat_npc_name")))
                textShown = true
            end
            if IsControlJustPressed(0, puff.control) then talkToNpc() end
        else
            hideText()
        end

        Wait(sleep)
    end
end

local function buildOnStart()
    Wait(5000)
    if generation == 0 then rebuildNpcs() end
end

---@return boolean
function IsNpcDialogOpen()
    return dialogOpen
end

local function onNpcOption(data, cb)
    if not dialogOpen then return cb({ success = false }) end

    local option = type(data) == "table" and data.id or nil
    local response = lib.callback.await("hype-addictions:server:chat-npc-option", false, option) or { success = false }
    local ped = getNearestPed()

    if response.success and response.data then
        if option == "buy" and response.data.code then
            playGesture(ped, "gesture_pleased")
        elseif option == "leave" then
            playGesture(ped, "gesture_displeased")
        else
            playGesture(ped, "gesture_shrug_soft")
        end
    end

    cb(response)

    if option == "leave" then
        if response.success then Wait(1500) end
        closeDialog()
    end
end

local function onNpcClose(_, cb)
    closeDialog()
    cb({ success = true })
end

local function onChatRequest(data, cb)
    local name = type(data) == "table" and CHAT_ACTIONS[data.action]
    if not name or not IsPhoneOpen() then return cb({ success = false, error = locale("error_invalid_action") }) end

    if data.action == "send" and GetSignalBars() == 0 then return cb({ success = false, error = locale("error_no_service") }) end

    local args = type(data.args) == "table" and data.args or {}
    local response = lib.callback.await("hype-addictions:server:" .. name, false, args[1], args[2], args[3])
    if type(response) ~= "table" then response = { success = response == true } end
    cb(response)
end

local function onChatWaypoint(data, cb)
    local x, y = tonumber(data and data.x), tonumber(data and data.y)
    if x and y then SetNewWaypoint(x + 0.0, y + 0.0) end
    cb({ success = x ~= nil and y ~= nil })
end

local function onChatMessage(data)
    if GetInvokingResource() then return end
    if IsPhoneOpen() then NuiMessage("phone:chat-message", data) end
end

local function onChatReceipt(data)
    if GetInvokingResource() then return end
    if IsPhoneOpen() then NuiMessage("phone:chat-receipt", data) end
end

local function onChatRoomRemoved(id)
    if GetInvokingResource() then return end
    if IsPhoneOpen() then NuiMessage("phone:chat-room-removed", { id = id }) end
end

local function onSettingsChanged(section)
    if section == "chat" or section == "general" then rebuildNpcs() end
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end
    if cam then RenderScriptCams(false, false, 0, true, true) end
    if dialogOpen then SetNuiFocus(false, false) end
    clearNpcs()
end

RegisterNUICallback("npc:option", onNpcOption)
RegisterNUICallback("npc:close", onNpcClose)
RegisterNUICallback("chat:request", onChatRequest)
RegisterNUICallback("chat:waypoint", onChatWaypoint)

RegisterNetEvent("hype-addictions:client:chat-message", onChatMessage)
RegisterNetEvent("hype-addictions:client:chat-receipt", onChatReceipt)
RegisterNetEvent("hype-addictions:client:chat-room-removed", onChatRoomRemoved)

AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)
AddEventHandler("hype-addictions:client:player-unloaded", closeDialog)
AddEventHandler("onResourceStop", onResourceStop)

CreateThread(watchNpcPoints)
CreateThread(buildOnStart)
