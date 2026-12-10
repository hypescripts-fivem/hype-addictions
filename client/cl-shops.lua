local GESTURES <const> = "gestures@m@standing@casual"

local built = { peds = {}, shopPeds = {}, blips = {}, zones = {}, points = {} }
local openShop = nil
local talking = nil
local textShown = false
local generation = 0

local function shopkeeperName(shop)
    return type(shop.npcName) == "string" and shop.npcName ~= "" and shop.npcName or locale(shop.label)
end

function IsShopOpen()
    return openShop ~= nil or talking ~= nil
end

local function gesture(entity, clip)
    if not entity or not DoesEntityExist(entity) then return end
    CreateThread(function()
        if not pcall(lib.requestAnimDict, GESTURES, 2000) then return end
        TaskPlayAnim(entity, GESTURES, clip, 4.0, -4.0, -1, 48, 0.0, false, false, false)
    end)
end

local function keeperOf(shopId)
    local here = GetEntityCoords(cache.ped)
    local best, bestDistance
    for _, entry in ipairs(built.shopPeds) do
        if entry.shop == shopId and DoesEntityExist(entry.ped) then
            local distance = #(GetEntityCoords(entry.ped) - here)
            if not bestDistance or distance < bestDistance then best, bestDistance = entry.ped, distance end
        end
    end
    if bestDistance and bestDistance < 6.0 then return best end
end

local function idle(ped, shop)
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
        idle(talking.ped, GetSettings("shops")[talking.shop])
    end
    talking = nil
    SetNuiFocus(false, false)
    NuiMessage("npc:close", {})
end

local opening = false

local function talkTo(shopId)
    if opening or talking or openShop or IsMeetOpen() or IsAdminOpen() or IsNpcDialogOpen() then return end
    ClosePhone(true)

    opening = true
    local response = lib.callback.await("hype-addictions:server:shop-talk", false, shopId)
    opening = false
    if not response or not response.success then
        return Notify(response and response.error or locale("error_shop_closed"), "error")
    end

    if textShown then
        exports['hype-core']:HideTextUI()
        textShown = false
    end

    local ped = keeperOf(shopId)
    talking = { shop = shopId, ped = ped }

    if ped then
        ClearPedTasks(ped)
        TaskTurnPedToFaceEntity(cache.ped, ped, 1000)
        gesture(ped, "gesture_hello")

        local from = GetOffsetFromEntityInWorldCoords(cache.ped, 0.45, -0.9, 0.65)
        local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
        local cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", from.x, from.y, from.z, 0.0, 0.0, 0.0, 45.0, false, 0)
        PointCamAtCoord(cam, head.x, head.y, head.z)
        SetCamActive(cam, true)
        RenderScriptCams(true, true, 500, true, true)
        talking.cam = cam
    end

    local data = response.data
    data.channel = "shop"
    SetNuiFocus(true, true)
    NuiMessage("npc:open", data)
end

local RESULT_GESTURES <const> = {
    bought = "gesture_pleased",
    counter = "gesture_no_way",
    insult = "gesture_what_hard",
    angry = "gesture_displeased",
    no_money = "gesture_what_hard",
}

RegisterNUICallback("shop:npc-option", function(data, cb)
    local current = talking
    if not current then return cb({ success = false, error = locale("error_shop_closed") }) end

    local option = type(data) == "table" and data.id or nil
    local value = type(data) == "table" and data.value or nil

    if option == "offer" and value ~= nil then
        gesture(cache.ped, "gesture_you_soft")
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
        gesture(current.ped, clip)
    else
        gesture(current.ped, "gesture_head_no")
    end

    cb(response)

    if option == "leave" or (response.success and response.data and response.data.close) then
        if response.success then Wait(1500) end
        if talking == current then endTalk() end
    end
end)

local function closeShop()
    if not openShop then return end
    openShop = nil
    SetNuiFocus(false, false)
    NuiMessage("shop:close", {})
end

local function open(shopId)
    local shop = GetSettings("shops")[shopId]
    if not shop or not shop.enabled then return end
    if shop.dialog then return talkTo(shopId) end

    local items = {}
    for _, row in ipairs(shop.items or {}) do
        items[#items + 1] = { item = row.item, label = locale("item_" .. row.item), price = row.price }
    end

    ClosePhone(true)
    openShop = shopId
    SetNuiFocus(true, true)
    NuiMessage("shop:open", { shop = shopId, title = locale(shop.label), currency = "$", items = items })
end

function ClearShops()
    local core = exports['hype-core']

    for _, ped in ipairs(built.peds) do core:RemovePed(ped) end
    for _, blip in ipairs(built.blips) do core:RemoveBlip(blip) end
    for _, zone in ipairs(built.zones) do core:RemoveZone(zone) end

    built = { peds = {}, shopPeds = {}, blips = {}, zones = {}, points = {} }

    if textShown then
        core:HideTextUI()
        textShown = false
    end
end

local function buildShops(gen)
    local core = exports['hype-core']
    local target = UseTarget()
    local distance = tonumber(GetSettings("general").interaction.distance) or 2.0

    for shopId, shop in pairs(GetSettings("shops")) do
        if type(shop) == "table" and shop.enabled then
            for index, location in ipairs(shop.locations or {}) do
                local coords = vec4(location.x + 0.0, location.y + 0.0, location.z + 0.0, (location.w or 0) + 0.0)

                if shop.ped and shop.ped ~= "" then
                    local ped = core:CreateFreezedPed(shop.ped, vec4(coords.x, coords.y, coords.z - 1.0, coords.w))
                    if generation ~= gen then
                        if ped then core:RemovePed(ped) end
                        return
                    end
                    if ped then
                        built.peds[#built.peds + 1] = ped
                        built.shopPeds[#built.shopPeds + 1] = { shop = shopId, ped = ped }
                        idle(ped, shop)
                    end
                end

                if shop.blip then
                    built.blips[#built.blips + 1] = core:CreateBlip(locale(shop.label), math.floor(shop.blip.sprite), math.floor(shop.blip.color), shop.blip.scale + 0.0, coords.xyz)
                end

                if target then
                    local name = ("hype-addictions:%s:%d"):format(shopId, index)
                    core:AddBoxZone(name, coords.xyz, vec3(1.5, 1.5, 2.0), coords.w, {
                        {
                            name = name,
                            label = shop.dialog and locale("target_chat_npc", shopkeeperName(shop)) or locale("target_shop", locale(shop.label)),
                            icon = shop.dialog and "fas fa-comments" or "fas fa-store",
                            distance = distance,
                            onSelect = function() open(shopId) end,
                        },
                    })
                    built.zones[#built.zones + 1] = name
                else
                    built.points[#built.points + 1] = { shop = shopId, coords = coords.xyz }
                end
            end
        end
    end
end

CreateThread(function()
    while true do
        local sleep = 1000
        local near = nil

        if #built.points > 0 and not openShop and not talking and not IsInSession() and not IsPhoneOpen() then
            local coords = GetEntityCoords(cache.ped)
            local distance = tonumber(GetSettings("general").interaction.distance) or 2.0

            for _, point in ipairs(built.points) do
                local gap = #(coords - point.coords)
                if gap <= distance then near = point break end
                if gap < 10.0 then sleep = 250 end
            end
        end

        local core = exports['hype-core']
        if near then
            sleep = 0
            if not textShown then
                local shop = GetSettings("shops")[near.shop]
                local key = GetSettings("general").keys.puff.label
                core:ShowTextUI(shop.dialog and locale("textui_chat_npc", key, shopkeeperName(shop)) or locale("textui_shop", key, locale(shop.label)))
                textShown = true
            end

            if IsControlJustPressed(0, GetSettings("general").keys.puff.control) then
                core:HideTextUI()
                textShown = false
                open(near.shop)
            end
        elseif textShown then
            core:HideTextUI()
            textShown = false
        end

        Wait(sleep)
    end
end)

local everBuilt = false

function RebuildShops()
    everBuilt = true
    generation = generation + 1
    local gen = generation

    closeShop()
    endTalk()
    ClearShops()
    buildShops(gen)
end

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "shops" or section == "general" then RebuildShops() end
end)

AddEventHandler("hype-core:client:player-unloaded", function()
    closeShop()
    endTalk()
end)

RegisterNUICallback("shop:buy", function(data, cb)
    if not openShop or type(data) ~= "table" then return cb({ success = false, error = locale("error_shop_closed") }) end

    local response = lib.callback.await("hype-addictions:server:shop-buy", false, openShop, data.item, data.amount)
    cb(response or { success = false, error = locale("error_shop_closed") })
end)

AddEventHandler("hype-addictions:client:ui-closed", function()
    openShop = nil
end)

CreateThread(function()
    Wait(5000)
    if not everBuilt then RebuildShops() end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    ClearShops()
    if talking and talking.cam then RenderScriptCams(false, false, 0, true, true) end
    if openShop or talking then SetNuiFocus(false, false) end
end)
