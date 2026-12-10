local current = { screen = nil, timecycle = nil, strength = nil, walk = nil, shake = nil, amplitude = nil }
local animToken = 0
local playingAnim = nil
local failedWalks = {}

local function name(value)
    return type(value) == "string" and value ~= "" and value or nil
end

function FxScreen(effect, looped)
    effect = name(effect)
    if effect == current.screen and looped then return end

    if current.screen then AnimpostfxStop(current.screen) end
    current.screen = nil
    if not effect then return end

    AnimpostfxPlay(effect, 0, looped == true)
    if looped then current.screen = effect end
end

function FxScreenFor(effect, seconds)
    effect = name(effect)
    if not effect or (tonumber(seconds) or 0) <= 0 then return end

    AnimpostfxPlay(effect, 0, false)
    SetTimeout(math.floor(seconds * 1000), function()
        if current.screen ~= effect then AnimpostfxStop(effect) end
    end)
end

function FxTimecycle(modifier, strength)
    modifier = name(modifier)
    strength = (tonumber(strength) or 1.0) + 0.0
    if not modifier and not current.timecycle then return end
    if modifier == current.timecycle and strength == current.strength then return end

    current.timecycle, current.strength = modifier, strength
    if not modifier then return ClearTimecycleModifier() end

    SetTimecycleModifier(modifier)
    SetTimecycleModifierStrength(strength)
end

function FxWalk(clipset)
    clipset = name(clipset)
    if clipset and failedWalks[clipset] then return false, "walk_not_found" end
    if clipset == current.walk then return true end

    local had = current.walk
    current.walk = nil
    if not clipset then
        if had then ResetPedMovementClipset(cache.ped, 1.0) end
        return true
    end

    local ok = pcall(lib.requestAnimSet, clipset, 5000)
    if not ok or not HasAnimSetLoaded(clipset) then
        failedWalks[clipset] = true
        if had then ResetPedMovementClipset(cache.ped, 1.0) end
        return false, "walk_not_found"
    end

    current.walk = clipset
    SetPedMovementClipset(cache.ped, clipset, 1.0)
    RemoveAnimSet(clipset)
    return true
end

function FxShake(shakeType, amplitude)
    shakeType = name(shakeType)
    amplitude = (tonumber(amplitude) or 0) + 0.0
    if amplitude <= 0 then shakeType = nil end
    if not shakeType and not current.shake then return end
    if shakeType == current.shake and amplitude == current.amplitude then return end

    StopGameplayCamShaking(true)
    current.shake, current.amplitude = shakeType, amplitude
    if shakeType then ShakeGameplayCam(shakeType, amplitude) end
end

function FxAnim(anim)
    local dict, clip = name(anim and anim.dict), name(anim and anim.clip)
    if not dict or not clip then return false, "anim_not_found" end
    if not DoesAnimDictExist(dict) then return false, "anim_not_found" end

    local ok = pcall(lib.requestAnimDict, dict, 5000)
    if not ok or not HasAnimDictLoaded(dict) then return false, "anim_not_found" end

    local seconds = math.max(1, tonumber(anim.seconds) or 5)
    local flag = math.floor(tonumber(anim.flag) or 0)
    TaskPlayAnim(cache.ped, dict, clip, 8.0, -8.0, math.floor(seconds * 1000), flag, 0.0, false, false, false)
    RemoveAnimDict(dict)

    Wait(100)
    if not IsEntityPlayingAnim(cache.ped, dict, clip, 3) then return false, "anim_not_found" end

    animToken = animToken + 1
    local token = animToken
    playingAnim = { dict = dict, clip = clip }

    SetTimeout(math.floor(seconds * 1000), function()
        if token ~= animToken then return end
        StopAnimTask(cache.ped, dict, clip, 2.0)
        playingAnim = nil
    end)

    return true
end

function FxStopAnim()
    animToken = animToken + 1
    if playingAnim then
        StopAnimTask(cache.ped, playingAnim.dict, playingAnim.clip, 2.0)
        playingAnim = nil
    end
end

function FxClearAll()
    FxStopAnim()
    if current.screen then AnimpostfxStop(current.screen) end
    ClearTimecycleModifier()
    StopGameplayCamShaking(true)
    ResetPedMovementClipset(cache.ped, 1.0)
    current = { screen = nil, timecycle = nil, strength = nil, walk = nil, shake = nil, amplitude = nil }
end

function FxActive()
    return current.screen ~= nil or current.timecycle ~= nil or current.walk ~= nil or current.shake ~= nil or playingAnim ~= nil
end
