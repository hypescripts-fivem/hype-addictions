local TEST_DISTANCE <const> = 3.0
local TESTED_DRUGS <const> = { "weed", "meth", "cocaine", "heroin" }

local intake = {}

local function testSettings()
    return GetSettings("general").tests
end

local function characterKey(source)
    return exports['hype-core']:GetPlayerIdentifier(source) or ("source:" .. source)
end

local function currentPromille(entry)
    local decay = tonumber(testSettings().promilleDecayPerMinute) or 0.01
    local minutes = (os.time() - entry.at) / 60
    return math.max(0, entry.promille - minutes * decay)
end

function RecordUse(source, substance, gain)
    local key = characterKey(source)
    local entry = intake[key] or { promille = 0, at = os.time(), lastUse = {} }

    entry.lastUse[substance] = os.time()

    if substance == "alcohol" then
        entry.promille = currentPromille(entry) + (tonumber(gain.level) or 0) * (tonumber(testSettings().promillePerLevel) or 0.03)
        entry.at = os.time()
    end

    intake[key] = entry
end

local function allowedJob(source)
    local job = exports['hype-core']:GetPlayerJob(source)
    local name = job and job.name
    for _, allowed in ipairs(testSettings().jobs or {}) do
        if allowed == name then return true end
    end
    return false
end

local function close(a, b)
    local pa, pb = GetPlayerPed(a), GetPlayerPed(b)
    if pa == 0 or pb == 0 then return false end
    return #(GetEntityCoords(pa) - GetEntityCoords(pb)) <= TEST_DISTANCE
end

local pending = {}

local function runTest(source, kind, target)
    local settings = testSettings()
    local item = kind == "alcohol" and settings.breathalyzerItem or settings.drugTestItem
    local core = exports['hype-core']

    target = tonumber(target)
    if not target or target == source or not GetPlayerName(target) then return Fail(locale("error_test_no_target")) end
    if not allowedJob(source) then return Fail(locale("error_no_permission")) end
    if not core:HasItem(source, item, 1) then return Fail(locale("notify_need_item", locale("item_" .. item))) end
    if not close(source, target) then return Fail(locale("error_too_far")) end
    pending[source] = target
    Notify(source, locale("notify_test_waiting"), "inform")

    local testerName = core:GetCharacterName(source) or GetPlayerName(source)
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
    if not close(source, target) then
        TriggerClientEvent("hype-addictions:client:test-cancelled", target)
        return Fail(locale("error_too_far"))
    end

    if kind == "drug" and not core:RemoveItem(source, item, 1) then
        return Fail(locale("notify_need_item", locale("item_" .. item)))
    end

    local entry = intake[characterKey(target)]
    local data = { kind = kind, name = core:GetCharacterName(target) or GetPlayerName(target) }

    if kind == "alcohol" then
        data.promille = entry and math.floor(currentPromille(entry) * 100 + 0.5) / 100 or 0
    else
        local windowSeconds = (tonumber(settings.drugWindowMinutes) or 60) * 60
        data.positive = false
        for _, drug in ipairs(TESTED_DRUGS) do
            local last = entry and entry.lastUse[drug]
            if last and os.time() - last <= windowSeconds then
                data.positive = true
                break
            end
        end
    end

    TriggerClientEvent("hype-addictions:client:test-result", source, data)
    TriggerClientEvent("hype-addictions:client:test-result", target, data)
    return Success(data)
end

lib.callback.register("hype-addictions:server:test-run", function(source, kind, target)
    if kind ~= "alcohol" and kind ~= "drug" then return Fail(locale("error_invalid_action")) end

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
end)

lib.callback.register("hype-addictions:server:test-allowed", function(source)
    return allowedJob(source)
end)

function UseTestItem(source, name)
    local settings = testSettings()
    local kind = name == settings.breathalyzerItem and "alcohol" or name == settings.drugTestItem and "drug" or nil
    if not kind then return false end

    if not allowedJob(source) then
        Notify(source, locale("error_no_permission"), "error")
        return true
    end

    TriggerClientEvent("hype-addictions:client:test-pick", source, kind)
    return true
end

local registered = {}

function RegisterTestItems()
    if GetResourceState("ox_inventory") == "started" then return end

    local settings = testSettings()
    for _, name in ipairs({ settings.breathalyzerItem, settings.drugTestItem }) do
        if type(name) == "string" and not registered[name] then
            registered[name] = true
            exports['hype-core']:RegisterUsableItem(name, function(source)
                if not UseTestItem(source, name) then Notify(source, locale("notify_item_unusable"), "error") end
            end)
        end
    end
end

AddEventHandler("hype-addictions:server:ready", RegisterTestItems)

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "general" then RegisterTestItems() end
end)

AddEventHandler("playerDropped", function()
    pending[source] = nil
end)
