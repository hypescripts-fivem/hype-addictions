---@class ActiveEffects
---@field screen string? Looped screen effect.
---@field timecycle string?
---@field strength number?
---@field walk string? Movement clipset.
---@field shake string? Gameplay cam shake type.
---@field amplitude number?

---@type ActiveEffects
local active = {}
local animToken = 0
local playingAnim = nil
local failedWalks = {}

---@return string?
local function toName(value)
    return type(value) == "string" and value ~= "" and value or nil
end

--- Plays a screen effect. Looped effects stay until replaced; playing the active one again does nothing.
---@param effect string?
---@param looped boolean?
---@return nil
function FxScreen(effect, looped)
    effect = toName(effect)
    if effect == active.screen and looped then return end

    if active.screen then AnimpostfxStop(active.screen) end
    active.screen = nil
    if not effect then return end

    AnimpostfxPlay(effect, 0, looped == true)
    if looped then active.screen = effect end
end

--- Plays a screen effect once for a number of seconds.
---@param effect string?
---@param seconds number?
---@return nil
function FxScreenFor(effect, seconds)
    effect = toName(effect)
    if not effect or (tonumber(seconds) or 0) <= 0 then return end

    AnimpostfxPlay(effect, 0, false)
    SetTimeout(math.floor(seconds * 1000), function()
        if active.screen ~= effect then AnimpostfxStop(effect) end
    end)
end

---@param modifier string? nil clears the timecycle modifier.
---@param strength number? 1.0 by default.
---@return nil
function FxTimecycle(modifier, strength)
    modifier = toName(modifier)
    strength = (tonumber(strength) or 1.0) + 0.0
    if not modifier and not active.timecycle then return end
    if modifier == active.timecycle and strength == active.strength then return end

    active.timecycle, active.strength = modifier, strength
    if not modifier then return ClearTimecycleModifier() end

    SetTimecycleModifier(modifier)
    SetTimecycleModifierStrength(strength)
end

--- Sets the movement clipset; nil resets it. Clipsets that failed to load once are not tried again.
---@param clipset string?
---@return boolean ok
---@return string? error
function FxWalk(clipset)
    clipset = toName(clipset)
    if clipset and failedWalks[clipset] then return false, "walk_not_found" end
    if clipset == active.walk then return true end

    local hadWalk = active.walk
    active.walk = nil
    if not clipset then
        if hadWalk then ResetPedMovementClipset(cache.ped, 1.0) end
        return true
    end

    local ok = pcall(lib.requestAnimSet, clipset, 5000)
    if not ok or not HasAnimSetLoaded(clipset) then
        failedWalks[clipset] = true
        if hadWalk then ResetPedMovementClipset(cache.ped, 1.0) end
        return false, "walk_not_found"
    end

    active.walk = clipset
    SetPedMovementClipset(cache.ped, clipset, 1.0)
    RemoveAnimSet(clipset)
    return true
end

---@param shakeType string? nil (or an amplitude of 0) stops the shake.
---@param amplitude number?
---@return nil
function FxShake(shakeType, amplitude)
    shakeType = toName(shakeType)
    amplitude = (tonumber(amplitude) or 0) + 0.0
    if amplitude <= 0 then shakeType = nil end
    if not shakeType and not active.shake then return end
    if shakeType == active.shake and amplitude == active.amplitude then return end

    StopGameplayCamShaking(true)
    active.shake, active.amplitude = shakeType, amplitude
    if shakeType then ShakeGameplayCam(shakeType, amplitude) end
end

--- Plays an animation for anim.seconds. Yields for 100 ms to check that it really plays.
---@param anim { dict: string, clip: string, seconds: number?, flag: number? }?
---@return boolean ok
---@return string? error
function FxAnim(anim)
    local dict, clip = toName(anim and anim.dict), toName(anim and anim.clip)
    if not dict or not clip or not DoesAnimDictExist(dict) then return false, "anim_not_found" end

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

local function stopAnim()
    animToken = animToken + 1
    if playingAnim then
        StopAnimTask(cache.ped, playingAnim.dict, playingAnim.clip, 2.0)
        playingAnim = nil
    end
end

--- Stops every effect this file started.
---@return nil
function FxClearAll()
    stopAnim()
    if active.screen then AnimpostfxStop(active.screen) end
    ClearTimecycleModifier()
    StopGameplayCamShaking(true)
    ResetPedMovementClipset(cache.ped, 1.0)
    active = {}
end

---@return boolean
function FxActive()
    return active.screen ~= nil or active.timecycle ~= nil or active.walk ~= nil or active.shake ~= nil or playingAnim ~= nil
end
