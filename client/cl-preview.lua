local DEFAULT_SECONDS <const> = 8
local WALK_DISTANCE <const> = 3.0
local WALK_SECONDS <const> = DEFAULT_SECONDS + 2

local preview = nil
local nextToken = 0

---@return string?
local function toName(value)
    return type(value) == "string" and value ~= "" and value or nil
end

---@return table
local function toTable(value)
    return type(value) == "table" and value or {}
end

---@param token integer
---@return boolean
local function isActivePreview(token)
    return preview ~= nil and preview.token == token
end

local function createCamera()
    local coords = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 2.4, 0.35)
    local cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, 50.0, false, 0)
    PointCamAtEntity(cam, cache.ped, 0.0, 0.0, 0.15, true)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 500, true, true)
    return cam
end

---@return nil
function StopPreview()
    if not preview then return end
    local current = preview
    preview = nil

    FxClearAll()
    if current.tempScreen then AnimpostfxStop(current.tempScreen) end
    StopCamShaking(current.cam, true)
    ClearPedTasks(cache.ped)
    RenderScriptCams(false, true, 500, true, true)
    DestroyCam(current.cam, false)

    SetEffectsPaused(false)
    NuiMessage("admin:preview-end", {})
end

--- Walks the ped a few metres to the side and back so the walk style can be seen.
---@param token integer
local function walkSideAndBack(token)
    local start = GetEntityCoords(cache.ped)
    local heading = GetEntityHeading(cache.ped)
    local side = GetOffsetFromEntityInWorldCoords(cache.ped, WALK_DISTANCE, 0.0, 0.0)

    CreateThread(function()
        for _, target in ipairs({ side, start }) do
            if not isActivePreview(token) then return end
            TaskGoStraightToCoord(cache.ped, target.x, target.y, target.z, 1.0, 6000, heading, 0.2)

            local giveUp = GetGameTimer() + 6000
            while isActivePreview(token) and GetGameTimer() < giveUp
                and #(GetEntityCoords(cache.ped) - target) > 0.4 do
                Wait(100)
            end
        end

        if isActivePreview(token) then
            SetEntityHeading(cache.ped, heading)
        end
    end)
end

local function shakePreviewCam(cam, shake)
    if toName(shake.type) and (tonumber(shake.amplitude) or 0) > 0 then
        ShakeCam(cam, shake.type, tonumber(shake.amplitude) + 0.0)
    end
end

-- Each preview player returns how many seconds the preview lasts, or nil and an error.

local function playScreen(effect)
    FxScreen(toName(effect.name), effect.looped ~= false)
    return DEFAULT_SECONDS
end

local function playTimecycle(effect)
    FxTimecycle(toName(effect.name), tonumber(effect.strength) or 1.0)
    return DEFAULT_SECONDS
end

local function playShake(effect, cam)
    shakePreviewCam(cam, effect)
    return DEFAULT_SECONDS
end

local function playWalk(effect, _, token)
    if not FxWalk(toName(effect.name)) then return nil, "Walk not found" end
    walkSideAndBack(token)
    return WALK_SECONDS
end

local function playAnim(effect)
    local ok = FxAnim(effect)
    if not ok then return nil, "Animation not found" end
    return math.max(1, tonumber(effect.seconds) or 5) + 1
end

local function playBlackout(effect)
    local seconds = 0
    local screen = toName(effect.screen)
    local screenSeconds = tonumber(effect.screenSeconds) or 0
    if screen and screenSeconds > 0 then
        AnimpostfxPlay(screen, 0, false)
        preview.tempScreen = screen
        seconds = screenSeconds
    end

    local anim = toTable(effect.anim)
    if toName(anim.dict) then
        local ok = FxAnim(anim)
        if not ok then return nil, "Animation not found" end
        seconds = math.max(seconds, tonumber(anim.seconds) or 4)
    end

    if seconds <= 0 then return nil, "Nothing to preview" end
    return seconds + 1
end

local function playStage(effect, cam, token)
    FxScreen(toName(effect.screen), true)
    local timecycle = toTable(effect.timecycle)
    FxTimecycle(toName(timecycle.name), tonumber(timecycle.strength) or 1.0)

    shakePreviewCam(cam, toTable(effect.shake))

    local seconds = DEFAULT_SECONDS
    local walks = toName(effect.walk) ~= nil
    if walks then
        if not FxWalk(effect.walk) then return nil, "Walk not found" end
        walkSideAndBack(token)
        seconds = WALK_SECONDS
    end

    local anim = toTable(effect.anim)
    if toName(anim.dict) then
        local animSeconds = math.max(1, tonumber(anim.seconds) or 5)
        local startAt = walks and WALK_SECONDS or 1
        SetTimeout(startAt * 1000, function()
            if isActivePreview(token) then
                ClearPedTasks(cache.ped)
                FxAnim(anim)
            end
        end)
        seconds = startAt + animSeconds + 1
    end

    return seconds
end

local PREVIEW_PLAYERS <const> = {
    screen = playScreen,
    timecycle = playTimecycle,
    shake = playShake,
    walk = playWalk,
    anim = playAnim,
    blackout = playBlackout,
    stage = playStage,
}

local function onPreview(data, cb)
    if not IsAdminOpen() then return cb({ success = false, error = locale("error_no_permission") }) end
    if type(data) ~= "table" or type(data.kind) ~= "string" or type(data.effect) ~= "table" then
        return cb({ success = false, error = "Unknown preview" })
    end
    if IsPedInAnyVehicle(cache.ped, false) or IsEntityDead(cache.ped) then
        return cb({ success = false, error = "Get out of the vehicle and stand up to preview." })
    end

    StopPreview()
    SetEffectsPaused(true)
    FxClearAll()

    nextToken = nextToken + 1
    local token = nextToken
    preview = { token = token, cam = createCamera() }

    local playPreview = PREVIEW_PLAYERS[data.kind]
    local seconds, err
    if playPreview then
        seconds, err = playPreview(data.effect, preview.cam, token)
    else
        err = "Unknown preview"
    end

    if not seconds then
        StopPreview()
        return cb({ success = false, error = err })
    end

    SetTimeout(math.floor(seconds * 1000), function()
        if isActivePreview(token) then StopPreview() end
    end)

    cb({ success = true, data = { seconds = seconds } })
end

local function onPreviewStop(_, cb)
    StopPreview()
    cb({ success = true })
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end
    if preview then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(preview.cam, false)
    end
end

RegisterNUICallback("admin:preview", onPreview)
RegisterNUICallback("admin:preview-stop", onPreviewStop)

AddEventHandler("onResourceStop", onResourceStop)
