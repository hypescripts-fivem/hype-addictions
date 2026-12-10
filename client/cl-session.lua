local session = nil

local dropped = {}

function IsInSession()
    return session ~= nil
end

function PickVisual(product)
    if product.bzzz and GetResourceState("bzzz_weeditems") == "started" then
        return product.bzzz
    end
    return product.fallback
end

local function request(fn, asset)
    local ok, result = pcall(fn, asset, 5000)
    return ok and result or nil
end

function AttachVisualProps(visual)
    local entities = {}
    local ped = cache.ped

    for _, prop in ipairs(visual.props or {}) do
        local model = prop.model and joaat(prop.model)

        if model and IsModelInCdimage(model) and request(lib.requestModel, prop.model) then
            local coords = GetEntityCoords(ped)
            local entity = CreateObject(model, coords.x, coords.y, coords.z + 0.2, true, true, false)
            local pos, rot = prop.pos or {}, prop.rot or {}

            AttachEntityToEntity(entity, ped, GetPedBoneIndex(ped, math.floor(prop.bone or 60309)),
                (pos.x or 0) + 0.0, (pos.y or 0) + 0.0, (pos.z or 0) + 0.0, (rot.x or 0) + 0.0, (rot.y or 0) + 0.0, (rot.z or 0) + 0.0,
                true, true, false, true, 1, true)

            SetModelAsNoLongerNeeded(model)
            entities[#entities + 1] = entity
        elseif prop.model then
            Debug("warning", "prop %s is not in the game, playing without it", prop.model)
        end
    end

    return entities
end

function DeleteVisualProps(entities)
    for _, entity in ipairs(entities) do
        if DoesEntityExist(entity) then
            DetachEntity(entity, true, false)
            DeleteEntity(entity)
        end
    end
end

function PlayVisualAnim(visual, duration)
    local anim = visual.anim
    if not anim or not anim.dict or not request(lib.requestAnimDict, anim.dict) then return end

    TaskPlayAnim(cache.ped, anim.dict, anim.clip, 3.0, 3.0, duration, anim.flag or 49, 0.0, false, false, false)
    RemoveAnimDict(anim.dict)
end

function StopVisualAnim(visual)
    local anim = visual.anim
    if anim and anim.dict then StopAnimTask(cache.ped, anim.dict, anim.clip, 1.0) end
end

local function dropProps(entities)
    local seconds = tonumber(GetSettings("general").session.droppedPropSeconds) or 10

    for _, entity in ipairs(entities) do
        if DoesEntityExist(entity) then
            DetachEntity(entity, true, true)
            SetEntityCollision(entity, true, true)
            ActivatePhysics(entity)
            dropped[entity] = true

            SetTimeout(seconds * 1000, function()
                dropped[entity] = nil
                if DoesEntityExist(entity) then DeleteEntity(entity) end
            end)
        end
    end
end

local SESSION_TEXT <const> = {
    alcohol = "textui_session_sip",
    cocaine = "textui_session_snort",
    heroin = "textui_session_inject",
}

local function showText(current)
    local keys = GetSettings("general").keys
    local key = SESSION_TEXT[current.product.substance] or "textui_session"
    exports['hype-core']:ShowTextUI(locale(key, keys.puff.label, current.left, current.total, keys.drop.label))
end

function StopSession(reason, notifyServer)
    local current = session
    if not current or current.ending then return end
    current.ending = true
    session = nil

    StopVisualAnim(current.visual)
    exports['hype-core']:HideTextUI()

    if reason == "finished" then
        DeleteVisualProps(current.props)
        Notify(locale("notify_finished"), "success")
    elseif current.product.kind == "tool" then
        DeleteVisualProps(current.props)
        if reason == "interrupted" then Notify(locale("notify_interrupted"), "error") end
    else
        dropProps(current.props)
        if reason == "interrupted" then Notify(locale("notify_interrupted"), "error") end
    end

    if notifyServer then TriggerServerEvent("hype-addictions:server:session-stop") end
end

local function interrupted()
    local ped = cache.ped
    local options = GetSettings("general").session

    if IsEntityDead(ped) or IsPedCuffed(ped) or exports['hype-core']:GetIsPlayerDead() then return true end
    if options.cancelOnRagdoll and (IsPedRagdoll(ped) or IsPedSwimming(ped) or IsPedFalling(ped)) then return true end
    if not options.allowInVehicle and cache.vehicle then return true end
    return false
end

lib.callback.register("hype-addictions:client:can-start", function()
    return not session and not IsBlackedOut() and not interrupted()
end)

local function puff(current)
    current.busy = true
    PlayVisualAnim(current.visual, -1)

    local endsAt = GetGameTimer() + (tonumber(current.product.puffMs) or 2500)
    while session == current and GetGameTimer() < endsAt do Wait(50) end
    if session ~= current then return end

    local ok, result = lib.callback.await("hype-addictions:server:puff", false, current.seq + 1)
    if session ~= current then return end
    current.busy = false

    if not ok then
        if result == "too_fast" then return end
        return StopSession("interrupted", result ~= "no_session")
    end

    current.seq = current.seq + 1
    current.left = result.left

    if result.finished then return StopSession("finished") end
    showText(current)
end

local function run(current)
    CreateThread(function()
        local nextCheck = 0

        while session == current do
            local keys = GetSettings("general").keys

            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 140, true)
            DisableControlAction(0, 141, true)
            DisableControlAction(0, 142, true)
            DisableControlAction(0, keys.drop.control, true)
            DisablePlayerFiring(cache.playerId, true)

            if GetGameTimer() >= nextCheck then
                nextCheck = GetGameTimer() + 250
                if interrupted() then
                    StopSession("interrupted", true)
                    break
                end
            end

            if not current.busy then
                if IsControlJustPressed(0, keys.puff.control) then
                    CreateThread(function() puff(current) end)
                elseif IsDisabledControlJustPressed(0, keys.drop.control) then
                    StopSession("dropped", true)
                    break
                end
            end

            Wait(0)
        end
    end)
end

RegisterNetEvent("hype-addictions:client:session-start", function(item, product, left)
    if session then StopSession("dropped", false) end

    local visual = PickVisual(product)
    local current = {
        item = item,
        product = product,
        visual = visual,
        props = AttachVisualProps(visual),
        left = left,
        total = left,
        seq = 0,
        busy = false,
        ending = false,
    }

    session = current
    PlayVisualAnim(visual, -1)
    showText(current)
    run(current)
end)

RegisterNetEvent("hype-addictions:client:session-ended", function(reason)
    StopSession(reason == "blackout" and "blackout" or "interrupted", false)
end)

RegisterNetEvent("hype-addictions:client:play-once", function(item, product)
    local visual = PickVisual(product)
    local props = AttachVisualProps(visual)
    local duration = tonumber(product.useMs) or 5000

    PlayVisualAnim(visual, duration)
    Wait(duration)
    StopVisualAnim(visual)
    DeleteVisualProps(props)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end

    if session then
        StopVisualAnim(session.visual)
        DeleteVisualProps(session.props)
        exports['hype-core']:HideTextUI()
        session = nil
    end

    for entity in pairs(dropped) do
        if DoesEntityExist(entity) then DeleteEntity(entity) end
    end
end)
