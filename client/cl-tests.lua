local TEST_DISTANCE <const> = 2.5
local ALCOHOL_LIMIT <const> = 0.5
local TARGET_ALCOHOL <const> = "hype-addictions:test-alcohol"
local TARGET_DRUG <const> = "hype-addictions:test-drug"

local allowed = false
local targetAdded = false
local consentAnswer = nil
local performing = false
local awaitingResult = false

---@param kind "alcohol"|"drug"
---@param target number? Server id of the tested player.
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

---@return number? serverId
local function getServerIdFromPed(entity)
    local player = NetworkGetPlayerIndexFromPed(entity)
    if not player or player == -1 then return nil end
    return GetPlayerServerId(player)
end

local function canTest()
    return allowed
end

--- Updates whether the player may test others, and adds the target options once.
local function refreshTarget()
    allowed = lib.callback.await("hype-addictions:server:test-allowed", false) == true

    local useTarget = GetResourceState("ox_target") == "started" or GetResourceState("qb-target") == "started"
    if not useTarget or targetAdded then return end
    targetAdded = true

    Modules.Client.Target.AddGlobalPlayer({
        {
            name = TARGET_ALCOHOL,
            label = locale("target_test_alcohol"),
            icon = "fas fa-wine-bottle",
            distance = TEST_DISTANCE,
            canInteract = canTest,
            onSelect = function(entity) runTest("alcohol", getServerIdFromPed(entity)) end,
        },
        {
            name = TARGET_DRUG,
            label = locale("target_test_drug"),
            icon = "fas fa-vial",
            distance = TEST_DISTANCE,
            canInteract = canTest,
            onSelect = function(entity) runTest("drug", getServerIdFromPed(entity)) end,
        },
    })
end

local function initTarget()
    Wait(2000)
    refreshTarget()
end

local function onTestPick(kind)
    if GetInvokingResource() then return end
    local player = lib.getClosestPlayer(GetEntityCoords(cache.ped), TEST_DISTANCE, false)
    runTest(kind, player and GetPlayerServerId(player) or nil)
end

--- Asks the local player (the one being tested) to take the test in the NUI and waits for the answer.
---@return "done"|"refused"|"cancelled"|"timeout"
local function onTestPerform(data)
    if IsEntityDead(cache.ped) or Framework.Client.GetIsPlayerDead() then return "done" end
    if performing or IsShopOpen() or IsAdminOpen() or IsMeetOpen() or IsNpcDialogOpen() then return "refused" end

    ClosePhone(true)
    performing = true
    consentAnswer = nil
    SetNuiFocus(true, true)
    NuiMessage("test:perform", data)

    local seconds = (tonumber(data.seconds) or 20) + (tonumber(data.holdSeconds) or 4)
    local deadline = GetGameTimer() + seconds * 1000
    while consentAnswer == nil and GetGameTimer() < deadline do Wait(100) end

    SetNuiFocus(false, false)
    performing = false

    if consentAnswer == nil then
        NuiMessage("test:perform-close", {})
        return "timeout"
    end
    if consentAnswer ~= "done" then NuiMessage("test:perform-close", {}) end
    awaitingResult = consentAnswer == "done"
    return consentAnswer
end

local function onNuiTestAnswer(data, cb)
    consentAnswer = data and data.outcome == "done" and "done" or "refused"
    cb({ success = true })
end

local function onTestCancelled()
    if GetInvokingResource() then return end
    if performing and consentAnswer == nil then consentAnswer = "cancelled" end
    awaitingResult = false
    NuiMessage("test:perform-close", {})
end

local function notifyTestResult(data)
    if data.kind == "alcohol" then
        local promille = tonumber(data.promille) or 0
        local overLimit = promille >= ALCOHOL_LIMIT
        Notify(locale("notify_test_result_alcohol", data.name, ("%.2f"):format(promille),
            locale(overLimit and "test_over_limit" or "test_under_limit")), overLimit and "error" or "success")
    else
        Notify(locale(data.positive and "notify_test_result_drug_positive" or "notify_test_result_drug_negative", data.name),
            data.positive and "error" or "success")
    end
end

--- The tested player sees the result in the NUI; anyone else (the tester) gets a notification.
local function onTestResult(data)
    if GetInvokingResource() then return end
    if awaitingResult then
        awaitingResult = false
        return NuiMessage("test:show", data)
    end

    notifyTestResult(data)
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end
    if targetAdded then
        pcall(Modules.Client.Target.RemoveGlobalPlayer, { TARGET_ALCOHOL, TARGET_DRUG })
    end
end

AddEventHandler("hype-addictions:client:player-loaded", refreshTarget)
AddEventHandler("hype-addictions:client:player-job-updated", refreshTarget)

RegisterNetEvent("hype-addictions:client:test-pick", onTestPick)
RegisterNetEvent("hype-addictions:client:test-cancelled", onTestCancelled)
RegisterNetEvent("hype-addictions:client:test-result", onTestResult)

lib.callback.register("hype-addictions:client:test-perform", onTestPerform)
RegisterNUICallback("test:answer", onNuiTestAnswer)

AddEventHandler("onResourceStop", onResourceStop)

CreateThread(initTarget)
