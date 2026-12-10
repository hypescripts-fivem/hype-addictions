local Effects <const> = require "shared.logic.effects"

local REMINDER_SECONDS <const> = 300
local RETRY_MS <const> = 5000
local HEARTBEAT_MS <const> = 1500
local SIDE_EFFECT_BLUR_MS <const> = 60000

local profile = nil
local profileKey = nil
local reminderSubstance = nil
local overdosed = false
local blackedOut = false
local paused = false
local blurUntil = 0

-- Timers of the effects loop; 0 means "not scheduled yet".
local nextFall, nextAnim, nextReminder, nextBeat = 0, 0, 0, 0
local timersFor = nil

---@return boolean
function IsBlackedOut()
    return blackedOut
end

local function isDead()
    return IsEntityDead(cache.ped) or Framework.Client.GetIsPlayerDead()
end

local function getStageEffects(substance, stage)
    local cfg = substance and GetSettings("substances")[substance]
    return cfg and cfg.effects and cfg.effects[stage] or nil
end

local function clearEffects()
    FxClearAll()
    if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(500) end
end

--- Applies the current stage profile (or clears it), with the side effect blur on top.
local function applyEffects()
    if blackedOut or paused then return end

    if isDead() then
        if FxActive() then FxClearAll() end
        return
    end

    local blur = GetGameTimer() < blurUntil

    if profile then
        FxWalk(profile.walk)
        FxShake(profile.shake.type, profile.shake.amplitude)
        FxScreen(profile.screen, true)
    else
        FxWalk(nil)
        FxShake(nil, 0)
        FxScreen(nil, true)
    end

    if blur then
        FxTimecycle("drug_flying_base", 0.6)
    elseif profile then
        FxTimecycle(profile.timecycle.name, profile.timecycle.strength)
    else
        FxTimecycle(nil, 0)
    end
end

--- Picks the strongest stage from the addictions and applies it.
local function refreshEffects()
    local substance, stage = Effects.pick(Addictions)
    profile = getStageEffects(substance, stage)
    profileKey = substance and (substance .. ":" .. stage) or nil
    overdosed = stage == "overdose"

    local withdrawals = {}
    for _, addiction in ipairs(Addictions) do
        withdrawals[#withdrawals + 1] = { id = addiction.id, tier = addiction.tier, intensity = addiction.intensity }
    end
    reminderSubstance = Effects.pick(withdrawals)

    applyEffects()
end

---@param value boolean
---@return nil
function SetEffectsPaused(value)
    paused = value == true
    if not paused then
        FxClearAll()
        refreshEffects()
    end
end

local function canAnimate()
    return not IsPedInAnyVehicle(cache.ped, false) and not IsInSession() and not IsPedCuffed(cache.ped)
        and not IsPedRagdoll(cache.ped) and not IsPedFalling(cache.ped) and not IsPedSwimming(cache.ped)
end

local function tickFalls(now)
    local fallDelay = Effects.delay(profile.falls, math.random)
    if not fallDelay then
        nextFall = 0
        return
    end

    if nextFall == 0 then nextFall = now + fallDelay * 1000 end
    if now < nextFall then return end

    if not IsInSession() and not IsPedInAnyVehicle(cache.ped, false) then
        SetPedToRagdoll(cache.ped, 1500, 1500, 0, false, false, false)
        nextFall = now + (Effects.delay(profile.falls, math.random) or 0) * 1000
    else
        nextFall = now + RETRY_MS
    end
end

local function tickStageAnim(now)
    local animDelay = profile.anim.dict ~= "" and Effects.delay(profile.anim.every, math.random) or nil
    if not animDelay then
        nextAnim = 0
        return
    end

    if nextAnim == 0 then nextAnim = now + animDelay * 1000 end
    if now < nextAnim then return end

    if canAnimate() then
        FxAnim(profile.anim)
        nextAnim = GetGameTimer() + (Effects.delay(profile.anim.every, math.random) or 0) * 1000
    else
        nextAnim = now + RETRY_MS
    end
end

local function tickReminderAndHeartbeat(now)
    if reminderSubstance and now >= nextReminder then
        if nextReminder > 0 then Notify(locale("notify_withdrawal_" .. reminderSubstance), "warning") end
        nextReminder = now + REMINDER_SECONDS * 1000
    elseif not reminderSubstance then
        nextReminder = 0
    end

    if overdosed and now >= nextBeat then
        PlaySoundFrontend(-1, "Beep_Red", "DLC_HEIST_HACKING_SNAKE_SOUNDS", true)
        nextBeat = now + HEARTBEAT_MS
    end
end

local function runEffectsLoop()
    while true do
        local now = GetGameTimer()

        if paused then
            Wait(500)
        elseif not profile and now >= blurUntil and not blackedOut then
            if FxActive() then FxClearAll() end
            nextFall, nextAnim, nextReminder, timersFor = 0, 0, 0, nil
            Wait(1000)
        else
            applyEffects()

            if timersFor ~= profileKey then
                timersFor = profileKey
                nextFall, nextAnim = 0, 0
            end

            if profile and not blackedOut and not isDead() then
                tickFalls(now)
                tickStageAnim(now)
            end

            if not blackedOut and not isDead() then
                tickReminderAndHeartbeat(now)
            end

            Wait(250)
        end
    end
end

--- Plays the wake up screen and animation of a substance after a blackout.
local function playWakeUp(substance)
    local wake = getStageEffects(substance, "blackout")
    if not wake or isDead() or paused then return end

    FxScreenFor(wake.screen, wake.screenSeconds)
    if wake.anim.dict == "" then return end

    local waitUntil = GetGameTimer() + 5000
    while IsPedRagdoll(cache.ped) and GetGameTimer() < waitUntil do Wait(100) end
    if canAnimate() then FxAnim(wake.anim) end
end

--- Fades the screen out and keeps the player ragdolled for `seconds`. Blocks the calling thread.
---@param seconds number
---@param substance string?
local function runBlackout(seconds, substance)
    if blackedOut then return end
    blackedOut = true

    StopSession("blackout", true)
    FxClearAll()
    DoScreenFadeOut(500)

    local endsAt = GetGameTimer() + seconds * 1000
    local nextRagdoll = 0

    while GetGameTimer() < endsAt do
        if isDead() then break end

        if GetGameTimer() >= nextRagdoll then
            SetPedToRagdoll(cache.ped, 4000, 4000, 0, false, false, false)
            nextRagdoll = GetGameTimer() + 3000
        end

        DisableAllControlActions(0)
        Wait(0)
    end

    DoScreenFadeIn(1500)
    blackedOut = false

    playWakeUp(substance)
    applyEffects()
end

local function playVomit()
    local dict = "oddjobs@taxi@tie"
    if lib.requestAnimDict(dict, 5000) then
        TaskPlayAnim(cache.ped, dict, "vomit_outside", 8.0, -8.0, 7000, 49, 0.0, false, false, false)
        RemoveAnimDict(dict)
    end

    local health = GetEntityHealth(cache.ped)
    SetEntityHealth(cache.ped, math.max(101, health - 10))
end

local function onSettingsChanged(section)
    if section ~= "substances" then return end
    if not paused and not blackedOut and FxActive() then FxClearAll() end
    refreshEffects()
end

local function onBlackout(seconds, substance)
    if GetInvokingResource() then return end
    runBlackout(tonumber(seconds) or 30, type(substance) == "string" and substance or nil)
end

local function onSideEffect(kind)
    if GetInvokingResource() then return end
    if kind == "faint" then
        return runBlackout(10)
    end

    if kind == "vomit" then playVomit() end

    blurUntil = GetGameTimer() + SIDE_EFFECT_BLUR_MS
    applyEffects()
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end
    clearEffects()
end

AddEventHandler("hype-addictions:state-changed", refreshEffects)
AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)

RegisterNetEvent("hype-addictions:client:blackout", onBlackout)
RegisterNetEvent("hype-addictions:client:side-effect", onSideEffect)

AddEventHandler("onResourceStop", onResourceStop)

CreateThread(runEffectsLoop)
