local SESSION_TEXT <const> = {
    alcohol = "textui_session_sip",
    cocaine = "textui_session_snort",
    heroin = "textui_session_inject",
}

-- Attack, aim and melee controls blocked while a session runs.
local BLOCKED_CONTROLS <const> = { 24, 25, 140, 141, 142 }

local session = nil
local droppedProps = {}

---@return boolean
function IsInSession()
    return session ~= nil
end

---@param product table
---@return ProductVisual
local function pickVisual(product)
    if product.bzzz and GetResourceState("bzzz_weeditems") == "started" then
        return product.bzzz
    end
    return product.fallback
end

--- Runs an ox_lib request function, returning nil instead of erroring when the asset can't be loaded.
local function tryRequest(requestFn, asset)
    local ok, result = pcall(requestFn, asset, 5000)
    return ok and result or nil
end

---@param visual ProductVisual
---@return number[] entities
local function attachVisualProps(visual)
    local entities = {}
    local ped = cache.ped

    for _, prop in ipairs(visual.props or {}) do
        local model = prop.model and joaat(prop.model)

        if model and IsModelInCdimage(model) and tryRequest(lib.requestModel, prop.model) then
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

---@param entities number[]
local function deleteVisualProps(entities)
    for _, entity in ipairs(entities) do
        if DoesEntityExist(entity) then
            DetachEntity(entity, true, false)
            DeleteEntity(entity)
        end
    end
end

---@param visual ProductVisual
---@param duration number
local function playVisualAnim(visual, duration)
    local anim = visual.anim
    if not anim or not anim.dict or not tryRequest(lib.requestAnimDict, anim.dict) then return end

    TaskPlayAnim(cache.ped, anim.dict, anim.clip, 3.0, 3.0, duration, anim.flag or 49, 0.0, false, false, false)
    RemoveAnimDict(anim.dict)
end

---@param visual ProductVisual
local function stopVisualAnim(visual)
    local anim = visual.anim
    if anim and anim.dict then StopAnimTask(cache.ped, anim.dict, anim.clip, 1.0) end
end

--- Detaches the props so they fall to the ground, and deletes them after a while.
---@param entities number[]
local function dropProps(entities)
    local seconds = tonumber(GetSettings("general").session.droppedPropSeconds) or 10

    for _, entity in ipairs(entities) do
        if DoesEntityExist(entity) then
            DetachEntity(entity, true, true)
            SetEntityCollision(entity, true, true)
            ActivatePhysics(entity)
            droppedProps[entity] = true

            SetTimeout(seconds * 1000, function()
                droppedProps[entity] = nil
                if DoesEntityExist(entity) then DeleteEntity(entity) end
            end)
        end
    end
end

local function showSessionText(current)
    local keys = GetSettings("general").keys
    local key = SESSION_TEXT[current.product.substance] or "textui_session"
    Modules.Client.TextUI.ShowTextUI(locale(key, keys.puff.label, current.left, current.total, keys.drop.label))
end

--- Ends the running session. Finished sessions and tools delete their props, anything else drops them.
---@param reason "finished"|"interrupted"|"dropped"|"blackout"|nil
---@param notifyServer boolean?
---@return nil
function StopSession(reason, notifyServer)
    local current = session
    if not current or current.ending then return end
    current.ending = true
    session = nil

    stopVisualAnim(current.visual)
    Modules.Client.TextUI.HideTextUI()

    if reason == "finished" or current.product.kind == "tool" then
        deleteVisualProps(current.props)
    else
        dropProps(current.props)
    end

    if reason == "finished" then
        Notify(locale("notify_finished"), "success")
    elseif reason == "interrupted" then
        Notify(locale("notify_interrupted"), "error")
    end

    if notifyServer then TriggerServerEvent("hype-addictions:server:session-stop") end
end

---@return boolean
local function isInterrupted()
    local ped = cache.ped
    local options = GetSettings("general").session

    if IsEntityDead(ped) or IsPedCuffed(ped) or Framework.Client.GetIsPlayerDead() then return true end
    if options.cancelOnRagdoll and (IsPedRagdoll(ped) or IsPedSwimming(ped) or IsPedFalling(ped)) then return true end
    if not options.allowInVehicle and cache.vehicle then return true end
    return false
end

local function canStartSession()
    return not session and not IsBlackedOut() and not isInterrupted()
end

--- Plays one puff and asks the server to count it. Ends the session when the server refuses or it is finished.
local function takePuff(current)
    current.busy = true
    playVisualAnim(current.visual, -1)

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
    showSessionText(current)
end

local function disableSessionControls(dropControl)
    for i = 1, #BLOCKED_CONTROLS do
        DisableControlAction(0, BLOCKED_CONTROLS[i], true)
    end
    DisableControlAction(0, dropControl, true)
    DisablePlayerFiring(cache.playerId, true)
end

--- Runs every frame while `current` is the active session: blocks combat, checks for interruptions and
--- handles the puff and drop keys.
local function runSessionLoop(current)
    local nextCheck = 0

    while session == current do
        local keys = GetSettings("general").keys
        disableSessionControls(keys.drop.control)

        if GetGameTimer() >= nextCheck then
            nextCheck = GetGameTimer() + 250
            if isInterrupted() then
                StopSession("interrupted", true)
                break
            end
        end

        if not current.busy then
            if IsControlJustPressed(0, keys.puff.control) then
                CreateThread(function() takePuff(current) end)
            elseif IsDisabledControlJustPressed(0, keys.drop.control) then
                StopSession("dropped", true)
                break
            end
        end

        Wait(0)
    end
end

local function onSessionStart(item, product, left)
    if GetInvokingResource() then return end
    if session then StopSession("dropped", false) end

    local visual = pickVisual(product)
    local current = {
        item = item,
        product = product,
        visual = visual,
        props = attachVisualProps(visual),
        left = left,
        total = left,
        seq = 0,
        busy = false,
        ending = false,
    }

    session = current
    playVisualAnim(visual, -1)
    showSessionText(current)
    CreateThread(function() runSessionLoop(current) end)
end

local function onSessionEnded(reason)
    if GetInvokingResource() then return end
    StopSession(reason == "blackout" and "blackout" or "interrupted", false)
end

local function onPlayOnce(_, product)
    if GetInvokingResource() then return end

    local visual = pickVisual(product)
    local props = attachVisualProps(visual)
    local duration = tonumber(product.useMs) or 5000

    playVisualAnim(visual, duration)
    Wait(duration)
    stopVisualAnim(visual)
    deleteVisualProps(props)
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end

    if session then
        stopVisualAnim(session.visual)
        deleteVisualProps(session.props)
        Modules.Client.TextUI.HideTextUI()
        session = nil
    end

    for entity in pairs(droppedProps) do
        if DoesEntityExist(entity) then DeleteEntity(entity) end
    end
end

lib.callback.register("hype-addictions:client:can-start", canStartSession)

RegisterNetEvent("hype-addictions:client:session-start", onSessionStart)
RegisterNetEvent("hype-addictions:client:session-ended", onSessionEnded)
RegisterNetEvent("hype-addictions:client:play-once", onPlayOnce)

AddEventHandler("onResourceStop", onResourceStop)
