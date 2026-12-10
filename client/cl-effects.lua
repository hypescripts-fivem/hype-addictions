local Effects <const> = require "shared.logic.effects"

local REMINDER_SECONDS <const> = 300
local RETRY_MS <const> = 5000

local profile = nil
local profileKey = nil
local reminderSubstance = nil
local overdosed = false
local blackedOut = false
local paused = false
local blurUntil = 0

function IsBlackedOut()
    return blackedOut
end

local function isDead()
    return IsEntityDead(cache.ped) or exports['hype-core']:GetIsPlayerDead()
end

local function stageOf(substance, stage)
    local cfg = substance and GetSettings("substances")[substance]
    return cfg and cfg.effects and cfg.effects[stage] or nil
end

function ClearEffects()
    FxClearAll()
    if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(500) end
end

local function apply()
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

function RefreshEffects()
    local substance, stage = Effects.pick(Addictions)
    local key = substance and (substance .. ":" .. stage) or nil
    profile = stageOf(substance, stage)
    profileKey = key

    overdosed = stage == "overdose"

    local withdrawals = {}
    for _, addiction in ipairs(Addictions) do
        withdrawals[#withdrawals + 1] = { id = addiction.id, tier = addiction.tier, intensity = addiction.intensity }
    end
    reminderSubstance = Effects.pick(withdrawals)

    apply()
end

AddEventHandler("hype-addictions:state-changed", RefreshEffects)

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section ~= "substances" then return end
    if not paused and not blackedOut and FxActive() then FxClearAll() end
    RefreshEffects()
end)

function SetEffectsPaused(value)
    paused = value == true
    if not paused then
        FxClearAll()
        RefreshEffects()
    end
end

local function canAnimate()
    return not IsPedInAnyVehicle(cache.ped, false) and not IsInSession() and not IsPedCuffed(cache.ped)
        and not IsPedRagdoll(cache.ped) and not IsPedFalling(cache.ped) and not IsPedSwimming(cache.ped)
end

CreateThread(function()
    local nextFall, nextAnim, nextReminder, nextBeat = 0, 0, 0, 0
    local timersFor = nil

    while true do
        local now = GetGameTimer()

        if paused then
            Wait(500)
        elseif not profile and now >= blurUntil and not blackedOut then
            if FxActive() then FxClearAll() end
            nextFall, nextAnim, nextReminder, timersFor = 0, 0, 0, nil
            Wait(1000)
        else
            apply()

            if timersFor ~= profileKey then
                timersFor = profileKey
                nextFall, nextAnim = 0, 0
            end

            if profile and not blackedOut and not isDead() then
                local fallDelay = Effects.delay(profile.falls, math.random)
                if fallDelay then
                    if nextFall == 0 then nextFall = now + fallDelay * 1000 end
                    if now >= nextFall then
                        if not IsInSession() and not IsPedInAnyVehicle(cache.ped, false) then
                            SetPedToRagdoll(cache.ped, 1500, 1500, 0, false, false, false)
                            nextFall = now + (Effects.delay(profile.falls, math.random) or 0) * 1000
                        else
                            nextFall = now + RETRY_MS
                        end
                    end
                else
                    nextFall = 0
                end

                local animDelay = profile.anim.dict ~= "" and Effects.delay(profile.anim.every, math.random) or nil
                if animDelay then
                    if nextAnim == 0 then nextAnim = now + animDelay * 1000 end
                    if now >= nextAnim then
                        if canAnimate() then
                            FxAnim(profile.anim)
                            nextAnim = GetGameTimer() + (Effects.delay(profile.anim.every, math.random) or 0) * 1000
                        else
                            nextAnim = now + RETRY_MS
                        end
                    end
                else
                    nextAnim = 0
                end
            end

            if not blackedOut and not isDead() then
                if reminderSubstance and now >= nextReminder then
                    if nextReminder > 0 then Notify(locale("notify_withdrawal_" .. reminderSubstance), "warning") end
                    nextReminder = now + REMINDER_SECONDS * 1000
                elseif not reminderSubstance then
                    nextReminder = 0
                end

                if overdosed and now >= nextBeat then
                    PlaySoundFrontend(-1, "Beep_Red", "DLC_HEIST_HACKING_SNAKE_SOUNDS", true)
                    nextBeat = now + 1500
                end
            end

            Wait(250)
        end
    end
end)

local function blackout(seconds, substance)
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

    local wake = stageOf(substance, "blackout")
    if wake and not isDead() and not paused then
        FxScreenFor(wake.screen, wake.screenSeconds)
        if wake.anim.dict ~= "" then
            local waitUntil = GetGameTimer() + 5000
            while IsPedRagdoll(cache.ped) and GetGameTimer() < waitUntil do Wait(100) end
            if canAnimate() then FxAnim(wake.anim) end
        end
    end

    apply()
end

RegisterNetEvent("hype-addictions:client:blackout", function(seconds, substance)
    blackout(tonumber(seconds) or 30, type(substance) == "string" and substance or nil)
end)

RegisterNetEvent("hype-addictions:client:side-effect", function(kind)
    if kind == "faint" then
        return blackout(10)
    end

    if kind == "vomit" then
        local dict = "oddjobs@taxi@tie"
        if lib.requestAnimDict(dict, 5000) then
            TaskPlayAnim(cache.ped, dict, "vomit_outside", 8.0, -8.0, 7000, 49, 0.0, false, false, false)
            RemoveAnimDict(dict)
        end

        local health = GetEntityHealth(cache.ped)
        SetEntityHealth(cache.ped, math.max(101, health - 10))
    end

    blurUntil = GetGameTimer() + 60000
    apply()
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    ClearEffects()
end)
