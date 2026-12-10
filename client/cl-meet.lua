local SPAWN_DISTANCE <const> = 60.0
local TALK_DISTANCE <const> = 2.0
local WANDER_SECONDS <const> = 30
local HOSTILE_SECONDS <const> = 120

local GESTURES <const> = "gestures@m@standing@casual"
local EXCHANGE <const> = "mp_common"
local CASH_PROP <const> = "prop_anim_cash_pile_01"
local GOODS_PROP <const> = "prop_paper_bag_small"
local HAND_BONE <const> = 57005 -- SKEL_R_Hand sits at the wrist on every ped, so each prop is pushed forward into the palm
local PROP_PLACEMENT <const> = {
    [CASH_PROP] = { 0.13, 0.03, 0.0, -90.0, 0.0, 0.0 },
    [GOODS_PROP] = { 0.16, -0.02, -0.03, -90.0, 0.0, 0.0 },
}

local CREW_SPOTS <const> = { { -1.4, -1.1 }, { 1.4, -1.1 }, { 0.0, -2.0 }, { -2.3, 0.3 } }
local CREW_SCENARIOS <const> = { "WORLD_HUMAN_GUARD_STAND", "WORLD_HUMAN_SMOKING", "WORLD_HUMAN_STAND_IMPATIENT", "WORLD_HUMAN_GUARD_STAND" }

local _, crewGroup = AddRelationshipGroup("HYPE_DEALER_CREW")
SetRelationshipBetweenGroups(0, crewGroup, crewGroup)

local deal = nil
local cam = nil
local textShown = false
local exchanging = false

function CallDispatch(kind, coords)
    if not GetSettings("dealers").dispatch then return end
    local ok, alert = pcall(require, "config.dispatch")
    if ok and type(alert) == "function" then pcall(alert, kind, coords) end
end

RegisterNetEvent("hype-addictions:client:dispatch", function(kind, point)
    if type(point) ~= "table" then return end
    CallDispatch(kind == "shots" and "shots" or "messaging", vec3(point.x + 0.0, point.y + 0.0, point.z + 0.0))
end)

function GetDealForPhone()
    if not deal then return nil end

    local point = deal.point
    local here = GetEntityCoords(cache.ped)
    local dx, dy = point.x - here.x, point.y - here.y
    local bearing = (math.deg(math.atan(dx, dy)) * -1 - GetEntityHeading(cache.ped)) % 360

    return {
        name = deal.name,
        point = { x = point.x, y = point.y },
        distance = math.floor(math.sqrt(dx * dx + dy * dy)),
        bearing = math.floor(-bearing % 360),
        seconds = deal.expiresAt and math.max(0, math.floor((deal.expiresAt - GetGameTimer()) / 1000)) or nil,
        met = deal.talking or false,
    }
end

function RouteToDeal()
    if not deal then return false end
    SetNewWaypoint(deal.point.x + 0.0, deal.point.y + 0.0)
    if deal.blip then exports['hype-core']:SetBlipRoute(deal.blip, true, 1) end
    return true
end

function IsMeetOpen()
    return exchanging or (deal ~= nil and deal.talking == true)
end

local function hideText()
    if textShown then
        exports['hype-core']:HideTextUI()
        textShown = false
    end
end

local function closeDialog(current)
    if cam then
        RenderScriptCams(false, true, 500, true, true)
        DestroyCam(cam, false)
        cam = nil
    end

    if current and current.talking then
        current.talking = false
        SetNuiFocus(false, false)
        NuiMessage("meet:close", {})
    end
end

local function gesture(entity, clip, delay)
    if not entity or not DoesEntityExist(entity) then return end

    CreateThread(function()
        if delay then Wait(delay) end
        if not DoesEntityExist(entity) or not pcall(lib.requestAnimDict, GESTURES, 2000) then return end
        TaskPlayAnim(entity, GESTURES, clip, 4.0, -4.0, -1, 48, 0.0, false, false, false)
    end)
end

local function attachToHand(object, ped, model)
    local p = PROP_PLACEMENT[model] or { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 }
    AttachEntityToEntity(object, ped, GetPedBoneIndex(ped, HAND_BONE), p[1], p[2], p[3], p[4], p[5], p[6], true, true, false, false, 2, true)
end

local function holdProp(ped, model)
    if not pcall(lib.requestModel, model, 2000) then return nil end

    local coords = GetEntityCoords(ped)
    local object = CreateObject(joaat(model), coords.x, coords.y, coords.z, false, false, false)
    SetModelAsNoLongerNeeded(joaat(model))
    SetEntityCollision(object, false, false)
    attachToHand(object, ped, model)
    return object
end

local function handOver(giver, taker, model)
    TaskPlayAnim(giver, EXCHANGE, "givetake1_a", 8.0, -8.0, 2000, 48, 0.0, false, false, false)
    TaskPlayAnim(taker, EXCHANGE, "givetake1_b", 8.0, -8.0, 2000, 48, 0.0, false, false, false)

    local object = holdProp(giver, model)
    Wait(1000)

    if object and DoesEntityExist(object) and DoesEntityExist(taker) then
        DetachEntity(object, false, false)
        attachToHand(object, taker, model)
    end
    Wait(900)

    if object and DoesEntityExist(object) then DeleteEntity(object) end
end

local function sideCamera(entity)
    if not cam then return end

    local from, to = GetEntityCoords(cache.ped), GetEntityCoords(entity)
    local direction = to - from
    local length = #direction
    if length < 0.1 then return end

    local middle = (from + to) / 2
    local side = vec3(-direction.y / length, direction.x / length, 0.0)
    local position = middle + side * 1.8 + vec3(0.0, 0.0, 0.25)

    local next = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", position.x, position.y, position.z, 0.0, 0.0, 0.0, 50.0, false, 0)
    PointCamAtCoord(next, middle.x, middle.y, middle.z + 0.1)
    SetCamActiveWithInterp(next, cam, 700, 1, 1)

    local old = cam
    cam = next
    SetTimeout(800, function() DestroyCam(old, false) end)
end

local function exchange(entity)
    if not pcall(lib.requestAnimDict, EXCHANGE, 2000) then return Wait(1500) end

    if #(GetEntityCoords(cache.ped) - GetEntityCoords(entity)) > 1.2 then
        TaskGoToEntity(cache.ped, entity, 2000, 1.0, 1.0, 1073741824, 0)
        local untilTime = GetGameTimer() + 2000
        while GetGameTimer() < untilTime and #(GetEntityCoords(cache.ped) - GetEntityCoords(entity)) > 1.2 do Wait(100) end
        ClearPedTasks(cache.ped)
    end

    TaskTurnPedToFaceEntity(cache.ped, entity, 600)
    TaskTurnPedToFaceEntity(entity, cache.ped, 600)
    Wait(600)

    sideCamera(entity)
    handOver(cache.ped, entity, CASH_PROP)
    Wait(300)
    if DoesEntityExist(entity) then handOver(entity, cache.ped, GOODS_PROP) end

    gesture(entity, "gesture_pleased")
    Wait(1200)
end

local function showGoods(entity)
    if not pcall(lib.requestAnimDict, EXCHANGE, 2000) then return end

    local object = holdProp(entity, GOODS_PROP)
    TaskPlayAnim(entity, EXCHANGE, "givetake1_a", 8.0, -8.0, 1800, 48, 0.0, false, false, false)
    Wait(1800)

    if object and DoesEntityExist(object) then DeleteEntity(object) end
end

local function releasePed(entity, seconds)
    SetTimeout(seconds * 1000, function()
        if DoesEntityExist(entity) then DeleteEntity(entity) end
    end)
end

local function spawnDealer(current)
    local point = current.point
    local ok = pcall(lib.requestModel, current.ped, 5000)
    if not ok or deal ~= current then return end

    local entity = CreatePed(4, joaat(current.ped), point.x + 0.0, point.y + 0.0, point.z - 1.0, (point.w or 0) + 0.0, true, true)
    SetModelAsNoLongerNeeded(joaat(current.ped))
    if entity == 0 then return end -- ped pool full: leave current.entity unset so the loop tries again

    SetEntityAsMissionEntity(entity, true, true)
    SetBlockingOfNonTemporaryEvents(entity, true)
    SetPedFleeAttributes(entity, 0, false)
    SetPedCanRagdollFromPlayerImpact(entity, false)
    SetPedRelationshipGroupHash(entity, crewGroup)
    TaskStartScenarioInPlace(entity, "WORLD_HUMAN_SMOKING", 0, true)

    local netId = NetworkGetNetworkIdFromEntity(entity)
    SetNetworkIdCanMigrate(netId, false)
    current.entity = entity

    local crew = current.crew
    local guardIds = {}
    if crew and crew.count > 0 and pcall(lib.requestModel, crew.ped, 5000) and deal == current then
        local heading = math.rad((point.w or 0) + 0.0)
        local right = vec2(math.cos(heading), math.sin(heading))
        local forward = vec2(-math.sin(heading), math.cos(heading))

        for index = 1, math.min(crew.count, #CREW_SPOTS) do
            local spot = CREW_SPOTS[index]
            local x = point.x + right.x * spot[1] + forward.x * spot[2]
            local y = point.y + right.y * spot[1] + forward.y * spot[2]
            local found, ground = GetGroundZFor_3dCoord(x, y, point.z + 1.0, false)
            local z = found and ground or point.z - 1.0

            local guard = CreatePed(4, joaat(crew.ped), x, y, z, (point.w or 0) + 0.0, true, true)
            SetEntityAsMissionEntity(guard, true, true)
            SetBlockingOfNonTemporaryEvents(guard, true)
            SetPedFleeAttributes(guard, 0, false)
            SetPedCanRagdollFromPlayerImpact(guard, false)
            SetPedRelationshipGroupHash(guard, crewGroup)
            TaskStartScenarioInPlace(guard, CREW_SCENARIOS[index], 0, true)

            local guardNet = NetworkGetNetworkIdFromEntity(guard)
            SetNetworkIdCanMigrate(guardNet, false)
            current.guards[#current.guards + 1] = guard
            guardIds[#guardIds + 1] = guardNet
        end
        SetModelAsNoLongerNeeded(joaat(crew.ped))
    end

    local pending = { [0] = netId }
    for index, guardNet in ipairs(guardIds) do pending[index] = guardNet end

    for _ = 1, 10 do
        if deal ~= current then return end
        for index, id in pairs(pending) do
            local callback = index == 0 and "deal-ped" or "deal-crew"
            if lib.callback.await("hype-addictions:server:" .. callback, false, current.id, id) then pending[index] = nil end
        end
        if not next(pending) then return end
        Wait(300)
    end
end

local function eachGuard(current, fn)
    for _, guard in ipairs(current.guards or {}) do
        if DoesEntityExist(guard) then fn(guard) end
    end
end

local function crewProvoked(current)
    for _, guard in ipairs(current.guards or {}) do
        if DoesEntityExist(guard) then
            if IsEntityDead(guard) then return true end
            if IsPlayerFreeAimingAtEntity(cache.playerId, guard) or IsPlayerTargettingEntity(cache.playerId, guard) then return true end
        end
    end
    return false
end

local function talk(current)
    if current.talking or not current.entity then return end
    ClosePhone(true)

    local response = lib.callback.await("hype-addictions:server:deal-talk", false, current.id)
    if deal ~= current then return end
    if not response or not response.success then
        return Notify(response and response.error or locale("error_deal_gone"), "error")
    end

    hideText()
    current.talking = true

    local entity = current.entity
    ClearPedTasks(entity)
    TaskTurnPedToFaceEntity(cache.ped, entity, 1000)
    TaskTurnPedToFaceEntity(entity, cache.ped, 1000)
    gesture(entity, "gesture_hello", 1200)

    local from = GetOffsetFromEntityInWorldCoords(cache.ped, 0.45, -0.9, 0.65)
    local head = GetPedBoneCoords(entity, 31086, 0.0, 0.0, 0.0)
    cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", from.x, from.y, from.z, 0.0, 0.0, 0.0, 45.0, false, 0)
    PointCamAtCoord(cam, head.x, head.y, head.z)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 500, true, true)

    local data = response.data
    SetNuiFocus(true, true)
    NuiMessage("meet:open", {
        name = data.name,
        text = data.text,
        total = data.total,
        currency = "$",
        labels = {
            pay = locale("meet_pay"),
            offer = locale("meet_offer"),
            leave = locale("meet_leave"),
            back = locale("meet_back"),
            send = locale("meet_send"),
            goods = locale("meet_ask_goods"),
            safe = locale("meet_ask_safe"),
            talk = locale("meet_ask_talk"),
        },
    })
end

local function clearMarkers(current)
    local core = exports['hype-core']
    if current.blip then core:RemoveBlip(current.blip) end
    if current.targeted and current.entity then core:RemoveLocalEntity(current.entity) end
    hideText()
end

function abandonDeal()
    if not deal then return end
    closeDialog(deal)
    clearMarkers(deal)
    if deal.entity and DoesEntityExist(deal.entity) then DeleteEntity(deal.entity) end
    eachGuard(deal, DeleteEntity)
    deal = nil
end

RegisterNetEvent("hype-addictions:client:deal-start", function(data)
    if deal then
        clearMarkers(deal)
        if deal.entity then releasePed(deal.entity, 0) end
        eachGuard(deal, function(guard) releasePed(guard, 0) end)
    end

    local point = data.point
    local current = {
        id = data.id,
        name = data.name,
        ped = data.ped,
        weapon = data.weapon,
        crew = type(data.crew) == "table" and data.crew or nil,
        guards = {},
        point = point,
        targeted = false,
        talking = false,
        provoked = false,
        expiresAt = GetGameTimer() + (data.seconds or 600) * 1000,
    }

    local core = exports['hype-core']
    current.blip = core:CreateBlip(locale("blip_meet", data.name), 140, 1, 0.8, vec3(point.x + 0.0, point.y + 0.0, point.z + 0.0))
    core:SetBlipRoute(current.blip, true, 1)
    Notify(locale("notify_meet", data.name, math.max(1, math.ceil((data.seconds or 600) / 60))), "inform")

    deal = current

    CreateThread(function()
        local destination = vec3(point.x + 0.0, point.y + 0.0, point.z + 0.0)

        while deal == current do
            local sleep = 500

            if IsEntityDead(cache.ped) or exports['hype-core']:GetIsPlayerDead() then
                lib.callback.await("hype-addictions:server:deal-cancel", false, current.id)
                if deal == current then abandonDeal() end
                break
            end

            local distance = #(GetEntityCoords(cache.ped) - destination)

            if not current.entity and distance < SPAWN_DISTANCE then
                spawnDealer(current)
            end

            local entity = current.entity
            if entity and DoesEntityExist(entity) and not current.provoked then
                sleep = 250

                if IsEntityDead(entity) then
                    current.provoked = true
                    if not lib.callback.await("hype-addictions:server:deal-provoke", false, current.id, "killed") then
                        Wait(500)
                        current.provoked = false
                    end
                elseif IsPlayerFreeAimingAtEntity(cache.playerId, entity) or IsPlayerTargettingEntity(cache.playerId, entity) or crewProvoked(current) then
                    current.provoked = true
                    lib.callback.await("hype-addictions:server:deal-provoke", false, current.id, "aimed")
                elseif UseTarget() then
                    if not current.targeted then
                        current.targeted = true
                        exports['hype-core']:AddLocalEntity(entity, {
                            {
                                name = "hype-addictions:dealer",
                                label = locale("target_dealer", current.name),
                                icon = "fas fa-comments",
                                distance = TALK_DISTANCE,
                                onSelect = function() talk(current) end,
                            },
                        })
                    end
                elseif not current.talking and not IsPhoneOpen() then
                    local near = #(GetEntityCoords(cache.ped) - GetEntityCoords(entity)) <= TALK_DISTANCE
                    if near then
                        sleep = 0
                        if not textShown then
                            exports['hype-core']:ShowTextUI(locale("textui_dealer", GetSettings("general").keys.puff.label, current.name))
                            textShown = true
                        end
                        if IsControlJustPressed(0, GetSettings("general").keys.puff.control) then talk(current) end
                    else
                        hideText()
                    end
                end
            end

            Wait(sleep)
        end
    end)
end)

local function afterDeal(current, reason)
    local entity = current.entity
    local alive = entity and DoesEntityExist(entity) and not IsEntityDead(entity)

    local function attack(ped, weapon)
        if IsEntityDead(ped) then return end
        ClearPedTasksImmediately(ped)
        GiveWeaponToPed(ped, joaat(weapon), 60, false, true)
        SetPedCombatAttributes(ped, 46, true)
        SetPedCombatAttributes(ped, 5, true)
        SetPedFleeAttributes(ped, 0, false)
        TaskCombatPed(ped, cache.ped, 0, 16)
    end

    if reason == "hostile" or reason == "killed" then
        local fighters = 0
        if alive then
            attack(entity, current.weapon)
            fighters = fighters + 1
        end
        eachGuard(current, function(guard)
            if not IsEntityDead(guard) then
                attack(guard, current.crew and current.crew.weapon or current.weapon)
                fighters = fighters + 1
            end
            releasePed(guard, HOSTILE_SECONDS)
        end)

        if fighters > 0 then CallDispatch("shots", GetEntityCoords(alive and entity or cache.ped)) end
        if entity and DoesEntityExist(entity) then releasePed(entity, alive and HOSTILE_SECONDS or 60) end
        return
    end

    eachGuard(current, function(guard)
        ClearPedTasks(guard)
        TaskWanderStandard(guard, 10.0, 10)
        releasePed(guard, WANDER_SECONDS)
    end)

    if alive then
        ClearPedTasks(entity)
        TaskWanderStandard(entity, 10.0, 10)
        releasePed(entity, WANDER_SECONDS)
    end

    if reason == "expired" then Notify(locale("notify_meet_expired"), "error") end
end

RegisterNetEvent("hype-addictions:client:deal-end", function(id, reason)
    local current = deal
    if not current or current.id ~= id then return end

    clearMarkers(current)
    deal = nil

    local entity = current.entity
    if not current.talking or not entity or not DoesEntityExist(entity) or (reason ~= "paid" and reason ~= "hostile") then
        closeDialog(current)
        return afterDeal(current, reason)
    end

    exchanging = true
    CreateThread(function()
        if reason == "paid" then
            exchange(entity)
        else
            gesture(entity, "gesture_bring_it_on")
            Wait(1200)
        end

        exchanging = false
        closeDialog(current)
        afterDeal(current, reason)
    end)
end)

RegisterNUICallback("meet:pay", function(_, cb)
    local current = deal
    if not current then return cb({ success = false, error = locale("error_deal_gone") }) end

    local response = lib.callback.await("hype-addictions:server:deal-pay", false, current.id) or { success = false }
    if not response.success then gesture(current.entity, "gesture_what_hard") end
    cb(response)
end)

local ASK_GESTURES <const> = {
    offer = "gesture_come_here_soft",
    talk = "gesture_shrug_hard",
}

RegisterNUICallback("meet:ask", function(data, cb)
    local current = deal
    if not current or not current.talking then return cb({ success = false, error = locale("error_deal_gone") }) end

    local topic = type(data) == "table" and data.topic or nil
    local response = lib.callback.await("hype-addictions:server:deal-ask", false, current.id, topic) or { success = false }

    if response.success then
        local entity = current.entity
        if topic == "goods" then
            if entity then CreateThread(function() showGoods(entity) end) end
        elseif topic == "safe" then
            gesture(entity, response.data and response.data.tense and "gesture_easy_now" or "gesture_shrug_soft")
        elseif ASK_GESTURES[topic] then
            gesture(entity, ASK_GESTURES[topic])
        end
    end

    cb(response)
end)

RegisterNUICallback("meet:offer", function(data, cb)
    local current = deal
    if not current then return cb({ success = false, error = locale("error_deal_gone") }) end

    gesture(cache.ped, "gesture_you_soft")
    Wait(math.random(600, 1000))

    local response = lib.callback.await("hype-addictions:server:deal-offer", false, current.id, data and data.total) or { success = false }
    if response.success and response.data and response.data.result == "counter" then
        gesture(current.entity, "gesture_no_way")
    elseif not response.success then
        gesture(current.entity, "gesture_head_no")
    end
    cb(response)
end)

RegisterNUICallback("meet:leave", function(_, cb)
    local current = deal
    if not current then return cb({ success = true }) end

    local response = lib.callback.await("hype-addictions:server:deal-ask", false, current.id, "leave")
    if response and response.success then
        gesture(cache.ped, "gesture_hand_down")
        gesture(current.entity, "gesture_displeased")
        cb({ success = true, data = { text = response.data.text } })
        Wait(1500)
    else
        cb({ success = true })
    end

    if deal == current then lib.callback.await("hype-addictions:server:deal-cancel", false, current.id) end
end)

AddEventHandler("hype-core:client:player-unloaded", abandonDeal)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if cam then RenderScriptCams(false, false, 0, true, true) end
    if exchanging or (deal and deal.talking) then SetNuiFocus(false, false) end
    abandonDeal()
end)
