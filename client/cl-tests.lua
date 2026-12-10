local TEST_DISTANCE <const> = 2.5
local allowed = false
local targetAdded = false
local consentAnswer = nil

local function runTest(kind, target)
    target = target or 0

    local dict = "mp_common"
    if lib.requestAnimDict(dict, 3000) then
        TaskPlayAnim(cache.ped, dict, "givetake1_a", 8.0, -8.0, 2000, 49, 0.0, false, false, false)
        RemoveAnimDict(dict)
    end

    local response = lib.callback.await("hype-addictions:server:test-run", false, kind, target)
    if not response or not response.success then
        Notify(response and response.error or locale("error_generic"), "error")
    elseif response.data and response.data.off then
        Notify(locale("notify_test_device_off"), "inform")
    end
end

local function serverIdOf(entity)
    local player = NetworkGetPlayerIndexFromPed(entity)
    if not player or player == -1 then return nil end
    return GetPlayerServerId(player)
end

local function refreshTarget()
    allowed = lib.callback.await("hype-addictions:server:test-allowed", false) == true

    local useTarget = GetResourceState("ox_target") == "started" or GetResourceState("qb-target") == "started"
    if not useTarget or targetAdded then return end
    targetAdded = true

    exports['hype-core']:AddGlobalPlayer({
        {
            name = "hype-addictions:test-alcohol",
            label = locale("target_test_alcohol"),
            icon = "fas fa-wine-bottle",
            distance = TEST_DISTANCE,
            canInteract = function() return allowed end,
            onSelect = function(entity) runTest("alcohol", serverIdOf(entity)) end,
        },
        {
            name = "hype-addictions:test-drug",
            label = locale("target_test_drug"),
            icon = "fas fa-vial",
            distance = TEST_DISTANCE,
            canInteract = function() return allowed end,
            onSelect = function(entity) runTest("drug", serverIdOf(entity)) end,
        },
    })
end

CreateThread(function()
    Wait(2000)
    refreshTarget()
end)

AddEventHandler("hype-core:client:player-loaded", refreshTarget)
AddEventHandler("hype-core:client:player-job-updated", refreshTarget)

RegisterNetEvent("hype-addictions:client:test-pick", function(kind)
    local player = lib.getClosestPlayer(GetEntityCoords(cache.ped), TEST_DISTANCE, false)
    runTest(kind, player and GetPlayerServerId(player) or nil)
end)

local performing = false
local awaitingResult = false

lib.callback.register("hype-addictions:client:test-perform", function(data)
    if IsEntityDead(cache.ped) or exports['hype-core']:GetIsPlayerDead() then return "done" end
    if performing or IsShopOpen() or IsAdminOpen() or IsMeetOpen() or IsNpcDialogOpen() then return "refused" end

    ClosePhone(true)
    performing = true
    consentAnswer = nil
    SetNuiFocus(true, true)
    NuiMessage("test:perform", data)

    local seconds = (tonumber(data.seconds) or 20) + (tonumber(data.holdSeconds) or 4)
    local untilTime = GetGameTimer() + seconds * 1000
    while consentAnswer == nil and GetGameTimer() < untilTime do Wait(100) end

    SetNuiFocus(false, false)
    performing = false

    if consentAnswer == nil then
        NuiMessage("test:perform-close", {})
        return "timeout"
    end
    if consentAnswer ~= "done" then NuiMessage("test:perform-close", {}) end
    awaitingResult = consentAnswer == "done"
    return consentAnswer
end)

RegisterNUICallback("test:answer", function(data, cb)
    consentAnswer = data and data.outcome == "done" and "done" or "refused"
    cb({ success = true })
end)

RegisterNetEvent("hype-addictions:client:test-cancelled", function()
    if performing and consentAnswer == nil then consentAnswer = "cancelled" end
    awaitingResult = false
    NuiMessage("test:perform-close", {})
end)

RegisterNetEvent("hype-addictions:client:test-result", function(data)
    if awaitingResult then
        awaitingResult = false
        return NuiMessage("test:show", data)
    end

    if data.kind == "alcohol" then
        local promille = tonumber(data.promille) or 0
        Notify(locale("notify_test_result_alcohol", data.name, ("%.2f"):format(promille),
            locale(promille >= 0.5 and "test_over_limit" or "test_under_limit")), promille >= 0.5 and "error" or "success")
    else
        Notify(locale(data.positive and "notify_test_result_drug_positive" or "notify_test_result_drug_negative", data.name),
            data.positive and "error" or "success")
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if targetAdded then
        pcall(function()
            exports['hype-core']:RemoveGlobalPlayer({ "hype-addictions:test-alcohol", "hype-addictions:test-drug" })
        end)
    end
end)
