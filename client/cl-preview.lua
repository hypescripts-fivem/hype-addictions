local DEFAULT_SECONDS <const> = 8
local WALK_DISTANCE <const> = 3.0

local preview = nil
local nextToken = 0

local function name(value)
    return type(value) == "string" and value ~= "" and value or nil
end

local function createCamera()
    local coords = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 2.4, 0.35)
    local cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, 50.0, false, 0)
    PointCamAtEntity(cam, cache.ped, 0.0, 0.0, 0.15, true)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 500, true, true)
    return cam
end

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

local function walkThere(token)
    local start = GetEntityCoords(cache.ped)
    local heading = GetEntityHeading(cache.ped)
    local side = GetOffsetFromEntityInWorldCoords(cache.ped, WALK_DISTANCE, 0.0, 0.0)

    CreateThread(function()
        for _, target in ipairs({ side, start }) do
            if not preview or preview.token ~= token then return end
            TaskGoStraightToCoord(cache.ped, target.x, target.y, target.z, 1.0, 6000, heading, 0.2)

            local giveUp = GetGameTimer() + 6000
            while preview and preview.token == token and GetGameTimer() < giveUp
                and #(GetEntityCoords(cache.ped) - target) > 0.4 do
                Wait(100)
            end
        end

        if preview and preview.token == token then
            SetEntityHeading(cache.ped, heading)
        end
    end)
end

local function play(kind, effect, cam, token)
    if kind == "screen" then
        FxScreen(name(effect.name), effect.looped ~= false)
        return DEFAULT_SECONDS
    end

    if kind == "timecycle" then
        FxTimecycle(name(effect.name), tonumber(effect.strength) or 1.0)
        return DEFAULT_SECONDS
    end

    if kind == "shake" then
        if name(effect.type) and (tonumber(effect.amplitude) or 0) > 0 then
            ShakeCam(cam, effect.type, tonumber(effect.amplitude) + 0.0)
        end
        return DEFAULT_SECONDS
    end

    if kind == "walk" then
        if not FxWalk(name(effect.name)) then return nil, "Walk not found" end
        walkThere(token)
        return DEFAULT_SECONDS + 2
    end

    if kind == "anim" then
        local ok = FxAnim(effect)
        if not ok then return nil, "Animation not found" end
        return math.max(1, tonumber(effect.seconds) or 5) + 1
    end

    if kind == "blackout" then
        local seconds = 0
        local screen = name(effect.screen)
        local screenSeconds = tonumber(effect.screenSeconds) or 0
        if screen and screenSeconds > 0 then
            AnimpostfxPlay(screen, 0, false)
            preview.tempScreen = screen
            seconds = screenSeconds
        end

        local anim = type(effect.anim) == "table" and effect.anim or {}
        if name(anim.dict) then
            local ok = FxAnim(anim)
            if not ok then return nil, "Animation not found" end
            seconds = math.max(seconds, tonumber(anim.seconds) or 4)
        end

        if seconds <= 0 then return nil, "Nothing to preview" end
        return seconds + 1
    end

    if kind == "stage" then
        FxScreen(name(effect.screen), true)
        local timecycle = type(effect.timecycle) == "table" and effect.timecycle or {}
        FxTimecycle(name(timecycle.name), tonumber(timecycle.strength) or 1.0)

        local shake = type(effect.shake) == "table" and effect.shake or {}
        if name(shake.type) and (tonumber(shake.amplitude) or 0) > 0 then
            ShakeCam(cam, shake.type, tonumber(shake.amplitude) + 0.0)
        end

        local seconds = DEFAULT_SECONDS
        if name(effect.walk) then
            if not FxWalk(effect.walk) then return nil, "Walk not found" end
            walkThere(token)
            seconds = DEFAULT_SECONDS + 2
        end

        local anim = type(effect.anim) == "table" and effect.anim or {}
        if name(anim.dict) then
            local animSeconds = math.max(1, tonumber(anim.seconds) or 5)
            local startAt = name(effect.walk) and (DEFAULT_SECONDS + 2) or 1
            SetTimeout(startAt * 1000, function()
                if preview and preview.token == token then
                    ClearPedTasks(cache.ped)
                    FxAnim(anim)
                end
            end)
            seconds = startAt + animSeconds + 1
        end

        return seconds
    end

    return nil, "Unknown preview"
end

RegisterNUICallback("admin:preview", function(data, cb)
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

    local seconds, err = play(data.kind, data.effect, preview.cam, token)
    if not seconds then
        StopPreview()
        return cb({ success = false, error = err })
    end

    SetTimeout(math.floor(seconds * 1000), function()
        if preview and preview.token == token then StopPreview() end
    end)

    cb({ success = true, data = { seconds = seconds } })
end)

RegisterNUICallback("admin:preview-stop", function(_, cb)
    StopPreview()
    cb({ success = true })
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if preview then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(preview.cam, false)
    end
end)
