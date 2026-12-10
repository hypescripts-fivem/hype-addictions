local GESTURES <const> = "gestures@m@standing@casual"

local RESULT_GESTURES <const> = {
    bought = "gesture_pleased",
    counter = "gesture_no_way",
    insult = "gesture_what_hard",
    angry = "gesture_displeased",
    no_money = "gesture_what_hard",
}

local built = { peds = {}, shopPeds = {}, blips = {}, zones = {}, points = {} }
local openShopId = nil
local talking = nil
local opening = false
local textShown = false
local generation = 0
local everBuilt = false

local function getShopkeeperName(shop)
    return type(shop.npcName) == "string" and shop.npcName ~= "" and shop.npcName or locale(shop.label)
end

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

local function findShopkeeper(shopId)
    local here = GetEntityCoords(cache.ped)
    local shopPeds = built.shopPeds
    local best, bestDistance
    for i = 1, #shopPeds do
        local entry = shopPeds[i]
        if entry.shop == shopId and DoesEntityExist(entry.ped) then
            local distance = #(GetEntityCoords(entry.ped) - here)
            if not bestDistance or distance < bestDistance then best, bestDistance = entry.ped, distance end
        end
    end
    if bestDistance and bestDistance < 6.0 then return best end
end

local function startIdle(ped, shop)
    ClearPedTasks(ped)
    if shop and shop.dialog and not shop.checkup then
        TaskStartScenarioInPlace(ped, "WORLD_HUMAN_STAND_MOBILE", 0, true)
    end
end

local function endTalk()
    if not talking then return end
    if talking.cam then
        RenderScriptCams(false, true, 500, true, true)
        DestroyCam(talking.cam, false)
    end
    if talking.ped and DoesEntityExist(talking.ped) then
        startIdle(talking.ped, GetSettings("shops")[talking.shop])
    end
    talking = nil
    SetNuiFocus(false, false)
    NuiMessage("npc:close", {})
end

---@return number cam
local function focusOnShopkeeper(ped)
    ClearPedTasks(ped)
    TaskTurnPedToFaceEntity(cache.ped, ped, 1000)
    playGesture(ped, "gesture_hello")

    local from = GetOffsetFromEntityInWorldCoords(cache.ped, 0.45, -0.9, 0.65)
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", from.x, from.y, from.z, 0.0, 0.0, 0.0, 45.0, false, 0)
    PointCamAtCoord(cam, head.x, head.y, head.z)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 500, true, true)
    return cam
end

local function talkToShopkeeper(shopId)
    if opening or talking or openShopId or IsMeetOpen() or IsAdminOpen() or IsNpcDialogOpen() then return end
    ClosePhone(true)

    opening = true
    local response = lib.callback.await("hype-addictions:server:shop-talk", false, shopId)
    opening = false
    if not response or not response.success then
        return Notify(response and response.error or locale("error_shop_closed"), "error")
    end

    hideText()

    local ped = findShopkeeper(shopId)
    talking = { shop = shopId, ped = ped }
    if ped then talking.cam = focusOnShopkeeper(ped) end

    local data = response.data
    data.channel = "shop"
    SetNuiFocus(true, true)
    NuiMessage("npc:open", data)
end

local function closeShop()
    if not openShopId then return end
    openShopId = nil
    SetNuiFocus(false, false)
    NuiMessage("shop:close", {})
end

local function openShop(shopId)
    local shop = GetSettings("shops")[shopId]
    if not shop or not shop.enabled then return end
    if shop.dialog then return talkToShopkeeper(shopId) end

    local items = {}
    for _, row in ipairs(shop.items or {}) do
        items[#items + 1] = { item = row.item, label = locale("item_" .. row.item), price = row.price }
    end

    ClosePhone(true)
    openShopId = shopId
    SetNuiFocus(true, true)
    NuiMessage("shop:open", { shop = shopId, title = locale(shop.label), currency = "$", items = items })
end

local function clearShops()
    for i = 1, #built.peds do RemoveFrozenPed(built.peds[i]) end
    for i = 1, #built.blips do RemoveMapBlip(built.blips[i]) end
    for i = 1, #built.zones do Modules.Client.Target.RemoveZone(built.zones[i]) end

    built = { peds = {}, shopPeds = {}, blips = {}, zones = {}, points = {} }

    hideText()
end

---@return boolean current false when a newer rebuild started while the ped was spawning
local function spawnShopkeeper(shopId, shop, coords, gen)
    local ped = CreateFrozenPed(shop.ped, vec4(coords.x, coords.y, coords.z - 1.0, coords.w))
    if generation ~= gen then
        if ped then RemoveFrozenPed(ped) end
        return false
    end
    if ped then
        built.peds[#built.peds + 1] = ped
        built.shopPeds[#built.shopPeds + 1] = { shop = shopId, ped = ped }
        startIdle(ped, shop)
    end
    return true
end

local function addShopZone(shopId, shop, index, coords, distance)
    local name = ("hype-addictions:%s:%d"):format(shopId, index)
    Modules.Client.Target.AddBoxZone(name, coords.xyz, vec3(1.5, 1.5, 2.0), coords.w, {
        {
            name = name,
            label = shop.dialog and locale("target_chat_npc", getShopkeeperName(shop)) or locale("target_shop", locale(shop.label)),
            icon = shop.dialog and "fas fa-comments" or "fas fa-store",
            distance = distance,
            onSelect = function() openShop(shopId) end,
        },
    })
    built.zones[#built.zones + 1] = name
end

local function buildShops(gen)
    local target = ShouldUseTarget()
    local distance = getInteractionDistance()

    for shopId, shop in pairs(GetSettings("shops")) do
        if type(shop) == "table" and shop.enabled then
            for index, location in ipairs(shop.locations or {}) do
                local coords = vec4(location.x + 0.0, location.y + 0.0, location.z + 0.0, (location.w or 0) + 0.0)

                if shop.ped and shop.ped ~= "" and not spawnShopkeeper(shopId, shop, coords, gen) then return end

                if shop.blip then
                    built.blips[#built.blips + 1] = CreateMapBlip(locale(shop.label), math.floor(shop.blip.sprite), math.floor(shop.blip.color), shop.blip.scale + 0.0, coords.xyz)
                end

                if target then
                    addShopZone(shopId, shop, index, coords, distance)
                else
                    built.points[#built.points + 1] = { shop = shopId, coords = coords.xyz }
                end
            end
        end
    end
end

local function closeAll()
    closeShop()
    endTalk()
end

local function rebuildShops()
    everBuilt = true
    generation = generation + 1
    local gen = generation

    closeAll()
    clearShops()
    buildShops(gen)
end

---@return table? point
---@return integer sleep
local function findNearPoint()
    local sleep = 1000
    local points = built.points
    if #points == 0 or openShopId or talking or IsInSession() or IsPhoneOpen() then return nil, sleep end

    local coords = GetEntityCoords(cache.ped)
    local distance = getInteractionDistance()

    for i = 1, #points do
        local point = points[i]
        local gap = #(coords - point.coords)
        if gap <= distance then return point, sleep end
        if gap < 10.0 then sleep = 250 end
    end
    return nil, sleep
end

local function watchShopPoints()
    while true do
        local near, sleep = findNearPoint()

        if near then
            sleep = 0
            local puff = GetSettings("general").keys.puff
            if not textShown then
                local shop = GetSettings("shops")[near.shop]
                local key = puff.label
                Modules.Client.TextUI.ShowTextUI(shop.dialog and locale("textui_chat_npc", key, getShopkeeperName(shop)) or locale("textui_shop", key, locale(shop.label)))
                textShown = true
            end

            if IsControlJustPressed(0, puff.control) then
                hideText()
                openShop(near.shop)
            end
        else
            hideText()
        end

        Wait(sleep)
    end
end

local function buildOnStart()
    Wait(5000)
    if not everBuilt then rebuildShops() end
end

---@return boolean
function IsShopOpen()
    return openShopId ~= nil or talking ~= nil
end

local function onShopNpcOption(data, cb)
    local current = talking
    if not current then return cb({ success = false, error = locale("error_shop_closed") }) end

    local option = type(data) == "table" and data.id or nil
    local value = type(data) == "table" and data.value or nil

    if option == "offer" and value ~= nil then
        playGesture(cache.ped, "gesture_you_soft")
        Wait(math.random(600, 1000))
    end

    local checkup = option == "checkup" and (GetSettings("shops")[current.shop] or {}).checkup
    if checkup then
        NuiMessage("npc:say", { text = locale("shopnpc_scanning") })
        if current.ped then TaskStartScenarioInPlace(current.ped, "WORLD_HUMAN_CLIPBOARD", 0, true) end
        Wait(math.floor((tonumber(checkup.seconds) or 5) * 1000))
        if current.ped and DoesEntityExist(current.ped) then ClearPedTasks(current.ped) end
        if talking ~= current then return cb({ success = false }) end
    end

    local response = lib.callback.await("hype-addictions:server:shop-option", false, option, value) or { success = false }

    if response.success and response.data then
        local clip = RESULT_GESTURES[response.data.result]
            or option == "leave" and "gesture_displeased"
            or option == "offer" and "gesture_come_here_soft"
            or "gesture_shrug_soft"
        playGesture(current.ped, clip)
    else
        playGesture(current.ped, "gesture_head_no")
    end

    cb(response)

    if option == "leave" or (response.success and response.data and response.data.close) then
        if response.success then Wait(1500) end
        if talking == current then endTalk() end
    end
end

local function onShopBuy(data, cb)
    if not openShopId or type(data) ~= "table" then return cb({ success = false, error = locale("error_shop_closed") }) end

    local response = lib.callback.await("hype-addictions:server:shop-buy", false, openShopId, data.item, data.amount)
    cb(response or { success = false, error = locale("error_shop_closed") })
end

local function onSettingsChanged(section)
    if section == "shops" or section == "general" then rebuildShops() end
end

local function onUiClosed()
    openShopId = nil
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end
    clearShops()
    if talking and talking.cam then RenderScriptCams(false, false, 0, true, true) end
    if openShopId or talking then SetNuiFocus(false, false) end
end

RegisterNUICallback("shop:npc-option", onShopNpcOption)
RegisterNUICallback("shop:buy", onShopBuy)

AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)
AddEventHandler("hype-addictions:client:player-unloaded", closeAll)
AddEventHandler("hype-addictions:client:ui-closed", onUiClosed)
AddEventHandler("onResourceStop", onResourceStop)

CreateThread(watchShopPoints)
CreateThread(buildOnStart)
