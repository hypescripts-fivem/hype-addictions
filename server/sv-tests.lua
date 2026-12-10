local TEST_DISTANCE <const> = 3.0
local TESTED_DRUGS <const> = { "weed", "meth", "cocaine", "heroin" }

local intake = {}
local pending = {}
local registeredItems = {}

local function getTestSettings()
    return GetSettings("general").tests
end

local function getCharacterKey(source)
    return Framework.Server.GetPlayerIdentifier(source) or ("source:" .. source)
end

local function getCurrentPromille(entry)
    local decay = tonumber(getTestSettings().promilleDecayPerMinute) or 0.01
    local minutes = (os.time() - entry.at) / 60
    return math.max(0, entry.promille - minutes * decay)
end

local function hasAllowedJob(source)
    local job = Framework.Server.GetPlayerJob(source)
    local name = job and job.name
    for _, allowed in ipairs(getTestSettings().jobs or {}) do
        if allowed == name then return true end
    end
    return false
end

local function arePlayersClose(a, b)
    local pa, pb = GetPlayerPed(a), GetPlayerPed(b)
    if pa == 0 or pb == 0 then return false end
    return #(GetEntityCoords(pa) - GetEntityCoords(pb)) <= TEST_DISTANCE
end

local function hasRecentDrugUse(entry, windowSeconds)
    if not entry then return false end
    for _, drug in ipairs(TESTED_DRUGS) do
        local last = entry.lastUse[drug]
        if last and os.time() - last <= windowSeconds then return true end
    end
    return false
end

local function buildTestResult(kind, target, settings)
    local entry = intake[getCharacterKey(target)]
    local data = { kind = kind, name = Framework.Server.GetCharacterName(target) or GetPlayerName(target) }

    if kind == "alcohol" then
        data.promille = entry and math.floor(getCurrentPromille(entry) * 100 + 0.5) / 100 or 0
    else
        data.positive = hasRecentDrugUse(entry, (tonumber(settings.drugWindowMinutes) or 60) * 60)
    end

    return data
end

--- Notes a substance use for breathalyzers and drug tests.
---@param source number The player's server id.
---@param substance string
---@param gain table The use's gain; `gain.level` raises the promille for alcohol.
function RecordUse(source, substance, gain)
    local key = getCharacterKey(source)
    local entry = intake[key] or { promille = 0, at = os.time(), lastUse = {} }

    entry.lastUse[substance] = os.time()

    if substance == "alcohol" then
        entry.promille = getCurrentPromille(entry) + (tonumber(gain.level) or 0) * (tonumber(getTestSettings().promillePerLevel) or 0.03)
        entry.at = os.time()
    end

    intake[key] = entry
end

local function runTest(source, kind, target)
    local settings = getTestSettings()
    local item = kind == "alcohol" and settings.breathalyzerItem or settings.drugTestItem

    target = tonumber(target)
    if not target or target == source or not GetPlayerName(target) then return Fail(locale("error_test_no_target")) end
    if not hasAllowedJob(source) then return Fail(locale("error_no_permission")) end
    if not Modules.Server.Inventory.HasItem(source, item, 1) then return Fail(locale("notify_need_item", locale("item_" .. item))) end
    if not arePlayersClose(source, target) then return Fail(locale("error_too_far")) end
    pending[source] = target
    Notify(source, locale("notify_test_waiting"), "inform")

    local testerName = Framework.Server.GetCharacterName(source) or GetPlayerName(source)
    local outcome = lib.callback.await("hype-addictions:client:test-perform", target, {
        kind = kind,
        tester = testerName,
        seconds = tonumber(settings.consentSeconds) or 20,
        holdSeconds = tonumber(kind == "alcohol" and settings.blowSeconds or settings.swabSeconds) or 4,
    })
    pending[source] = nil

    if outcome == "cancelled" then return Success({}) end
    if outcome ~= "done" then
        Notify(target, locale("notify_test_refused_self"), "inform")
        return Fail(locale(outcome == "timeout" and "notify_test_timeout" or "notify_test_refused"))
    end
    if not arePlayersClose(source, target) then
        TriggerClientEvent("hype-addictions:client:test-cancelled", target)
        return Fail(locale("error_too_far"))
    end

    if kind == "drug" and not Modules.Server.Inventory.RemoveItem(source, item, 1) then
        return Fail(locale("notify_need_item", locale("item_" .. item)))
    end

    local data = buildTestResult(kind, target, settings)
    TriggerClientEvent("hype-addictions:client:test-result", source, data)
    TriggerClientEvent("hype-addictions:client:test-result", target, data)
    return Success(data)
end

local function onTestRun(source, kind, target)
    if kind ~= "alcohol" and kind ~= "drug" then return Fail(locale("error_invalid_action")) end

    -- A second use while waiting for the target's consent cancels the test
    if pending[source] then
        TriggerClientEvent("hype-addictions:client:test-cancelled", pending[source])
        pending[source] = nil
        return Success({ off = true })
    end

    local ok, response = pcall(runTest, source, kind, target)
    if not ok then
        pending[source] = nil
        Debug("error", "test failed: %s", tostring(response))
        return Fail(locale("error_generic"))
    end
    return response
end

--- Handles using a breathalyzer or drug test item.
---@param source number The player's server id.
---@param name string The item name.
---@return boolean handled false when the item is not a test item
function UseTestItem(source, name)
    local settings = getTestSettings()
    local kind = name == settings.breathalyzerItem and "alcohol" or name == settings.drugTestItem and "drug" or nil
    if not kind then return false end

    if not hasAllowedJob(source) then
        Notify(source, locale("error_no_permission"), "error")
        return true
    end

    TriggerClientEvent("hype-addictions:client:test-pick", source, kind)
    return true
end

local function registerTestItems()
    if Modules.Server.Inventory.Name == "ox_inventory" then return end

    local settings = getTestSettings()
    for _, name in ipairs({ settings.breathalyzerItem, settings.drugTestItem }) do
        if type(name) == "string" and not registeredItems[name] then
            registeredItems[name] = true
            Framework.Server.RegisterUsableItem(name, function(source)
                if not UseTestItem(source, name) then Notify(source, locale("notify_item_unusable"), "error") end
            end)
        end
    end
end

local function onSettingsChanged(section)
    if section == "general" then registerTestItems() end
end

local function onPlayerDropped()
    pending[source] = nil
end

lib.callback.register("hype-addictions:server:test-run", onTestRun)
lib.callback.register("hype-addictions:server:test-allowed", hasAllowedJob)

AddEventHandler("hype-addictions:server:ready", registerTestItems)
AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)
AddEventHandler("playerDropped", onPlayerDropped)
