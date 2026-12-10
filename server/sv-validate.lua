local ITEM_PATTERN <const> = "^[%w_]+$"
local PRODUCT_KINDS <const> = { single = true, tool = true, edible = true, grinder = true }

local function checkNumber(value, min, max, integer)
    value = tonumber(value)
    if not value or value ~= value or value < min or value > max then return nil end
    if integer then
        if value ~= math.floor(value) then return nil end
        return math.tointeger(value)
    end
    return value
end

local function checkString(value, maxLength, allowEmpty)
    if type(value) ~= "string" then return nil end
    value = TrimString(value)
    if (#value == 0 and not allowEmpty) or #value > maxLength then return nil end
    return value
end

local function checkItemName(value)
    local name = checkString(value, 64)
    if not name or not name:match(ITEM_PATTERN) then return nil end
    return name
end

local function checkBoolean(value)
    if type(value) ~= "boolean" then return nil end
    return value
end

local function checkFields(value, checks, prefix)
    if type(value) ~= "table" then return nil, prefix end

    local out = {}
    for key, check in pairs(checks) do
        local result = check(value[key])
        if result == nil then return nil, prefix .. "." .. key end
        out[key] = result
    end
    return out
end

local function makeOptional(check)
    return function(v)
        if v == nil then return false end
        return check(v)
    end
end

local function dropFalse(tbl)
    for key, value in pairs(tbl) do
        if value == false then tbl[key] = nil end
    end
    return tbl
end

local COORD_CHECKS <const> = {
    x = function(v) return checkNumber(v, -10000, 10000) end,
    y = function(v) return checkNumber(v, -10000, 10000) end,
    z = function(v) return checkNumber(v, -1000, 3000) end,
    w = function(v) return checkNumber(v or 0, -360, 360) end,
}

-- A missing list counts as empty, so a minCount above 0 also rejects nil
local function checkCoordList(value, minCount, maxCount, label)
    local list = value == nil and {} or value
    if type(list) ~= "table" or #list < minCount or #list > maxCount then return nil, label end

    local out = {}
    for index, location in ipairs(list) do
        local clean, err = checkFields(location, COORD_CHECKS, ("%s[%d]"):format(label, index))
        if not clean then return nil, err end
        out[index] = clean
    end
    return out
end

local function checkItemList(list, maxCount, label)
    if type(list) ~= "table" or #list > maxCount then return nil, label end

    local out = {}
    for index, entry in ipairs(list) do
        local name = checkItemName(entry)
        if not name then return nil, ("%s[%d]"):format(label, index) end
        out[index] = name
    end
    return out
end

-- A { low, high } pair with both ends in [min, max]; returns the two numbers
local function checkNumberRange(value, min, max)
    if type(value) ~= "table" then return nil end
    local low, high = checkNumber(value[1], min, max), checkNumber(value[2], min, max)
    if not low or not high or high < low then return nil end
    return low, high
end

local function checkSubstanceId(value)
    return GetSettings("substances")[value] and value or nil
end

local function checkKey(value)
    return checkFields(value, {
        control = function(v) return checkNumber(v, 0, 400, true) end,
        label = function(v) return checkString(v, 12) end,
    }, "key")
end

local function validatePhoneHack(value)
    if value == nil then return lib.table.deepclone(LoadDefaultSettings("general").phoneHack) end

    local defaults = LoadDefaultSettings("general").phoneHack
    local out, err = checkFields(value, {
        enabled = checkBoolean,
        station = function(v) return checkString(v or defaults.station, 32) end,
        lives = function(v) return checkNumber(v, 1, 10, true) end,
        cooldownMinutes = function(v) return checkNumber(v, 0, 1440) end,
        minSeconds = function(v) return checkNumber(v, 0, 300) end,
    }, "phoneHack")
    if not out then return nil, err end

    local stages = value.stageSeconds == nil and defaults.stageSeconds or value.stageSeconds
    if type(stages) ~= "table" or #stages < 1 or #stages > 8 then return nil, "phoneHack.stageSeconds" end
    out.stageSeconds = {}
    for index, seconds in ipairs(stages) do
        local clean = checkNumber(seconds, 3, 60)
        if not clean then return nil, ("phoneHack.stageSeconds[%d]"):format(index) end
        out.stageSeconds[index] = clean
    end

    local monitor = value.monitor
    if type(monitor) ~= "table" or not monitor.screenDict then monitor = defaults.monitor end
    out.monitor, err = checkFields(monitor, {
        model = function(v) return checkString(v, 64) end,
        screenDict = function(v) return checkString(v, 64) end,
        screenTexture = function(v) return checkString(v, 64) end,
        keyboard = function(v) return checkString(v or "", 64, true) end,
        facesForward = function(v) return v == true end,
    }, "phoneHack.monitor")
    if not out.monitor then return nil, err end

    out.jobs, err = checkItemList(value.jobs == nil and {} or value.jobs, 20, "phoneHack.jobs")
    if not out.jobs then return nil, err end

    out.locations, err = checkCoordList(value.locations, 0, 20, "phoneHack.locations")
    if not out.locations then return nil, err end
    return out
end

local function validateGeneral(value)
    if type(value) ~= "table" then return nil, "general" end

    local keys = type(value.keys) == "table" and value.keys or {}
    local puff, drop = checkKey(keys.puff), checkKey(keys.drop)
    if not puff then return nil, "keys.puff" end
    if not drop then return nil, "keys.drop" end

    local session, err = checkFields(value.session, {
        allowInVehicle = checkBoolean,
        cancelOnRagdoll = checkBoolean,
        droppedPropSeconds = function(v) return checkNumber(v, 0, 300) end,
    }, "session")
    if not session then return nil, err end

    local interaction
    interaction, err = checkFields(value.interaction, {
        target = checkBoolean,
        distance = function(v) return checkNumber(v, 0.5, 10) end,
        maxDistance = function(v) return checkNumber(v, 0.5, 30) end,
    }, "interaction")
    if not interaction then return nil, err end
    if interaction.maxDistance < interaction.distance then return nil, "interaction.maxDistance" end

    local tests
    tests, err = checkFields(value.tests, {
        breathalyzerItem = checkItemName,
        drugTestItem = checkItemName,
        consentSeconds = function(v) return checkNumber(v, 3, 120) end,
        blowSeconds = function(v) return checkNumber(v or 4, 1, 20) end,
        swabSeconds = function(v) return checkNumber(v or 3, 1, 20) end,
        promillePerLevel = function(v) return checkNumber(v, 0, 1) end,
        promilleDecayPerMinute = function(v) return checkNumber(v, 0, 1) end,
        drugWindowMinutes = function(v) return checkNumber(v, 1, 1440) end,
    }, "tests")
    if not tests then return nil, err end

    tests.jobs, err = checkItemList(value.tests.jobs, 20, "tests.jobs")
    if not tests.jobs then return nil, err end

    local out
    out, err = checkFields(value, {
        hudCommandSeconds = function(v) return checkNumber(v, 1, 60) end,
        tickSeconds = function(v) return checkNumber(v, 5, 600, true) end,
        saveMinutes = function(v) return checkNumber(v, 1, 60) end,
    }, "general")
    if not out then return nil, err end

    out.keys = { puff = puff, drop = drop }
    out.session = session
    out.interaction = interaction
    out.tests = tests

    out.phoneHack, err = validatePhoneHack(value.phoneHack)
    if not out.phoneHack then return nil, err end
    return out
end

local function checkEffectName(value)
    return checkString(value, 64, true)
end

local function checkSecondsRange(value, least)
    if type(value) ~= "table" then return nil end
    local low, high = checkNumber(value[1], 0, 3600, true), checkNumber(value[2], 0, 3600, true)
    if not low or not high or low > high then return nil end
    if high > 0 and low < least then return nil end
    return { low, high }
end

local function validateEffectAnim(value, label, timed)
    local checks = {
        dict = checkEffectName,
        clip = checkEffectName,
        flag = function(v) return checkNumber(v, 0, 65535, true) end,
        seconds = function(v) return checkNumber(v, 1, 60) end,
    }
    local out, err = checkFields(value, checks, label)
    if not out then return nil, err end

    if timed then
        out.every = checkSecondsRange(value.every, out.dict ~= "" and 10 or 0)
        if not out.every then return nil, label .. ".every" end
    end
    return out
end

local function validateEffectStage(value, label)
    local out, err = checkFields(value, {
        screen = checkEffectName,
        walk = checkEffectName,
    }, label)
    if not out then return nil, err end

    out.timecycle, err = checkFields(value.timecycle, {
        name = checkEffectName,
        strength = function(v) return checkNumber(v, 0, 1) end,
    }, label .. ".timecycle")
    if not out.timecycle then return nil, err end

    out.shake, err = checkFields(value.shake, {
        type = checkEffectName,
        amplitude = function(v) return checkNumber(v, 0, 5) end,
    }, label .. ".shake")
    if not out.shake then return nil, err end

    out.anim, err = validateEffectAnim(value.anim, label .. ".anim", true)
    if not out.anim then return nil, err end

    out.falls = checkSecondsRange(value.falls, 10)
    if not out.falls then return nil, label .. ".falls" end
    return out
end

local function validateBlackoutStage(value, label)
    local out, err = checkFields(value, {
        screen = checkEffectName,
        screenSeconds = function(v) return checkNumber(v, 0, 60) end,
    }, label)
    if not out then return nil, err end

    out.anim, err = validateEffectAnim(value.anim, label .. ".anim", false)
    if not out.anim then return nil, err end
    return out
end

local function validateSubstanceEffects(value, id)
    local label = id .. ".effects"
    if type(value) ~= "table" then return nil, label end

    local out, err = {}, nil
    for _, stage in ipairs({ "withdrawal1", "withdrawal2", "withdrawal3", "overdose" }) do
        out[stage], err = validateEffectStage(value[stage], label .. "." .. stage)
        if not out[stage] then return nil, err end
    end

    out.blackout, err = validateBlackoutStage(value.blackout, label .. ".blackout")
    if not out.blackout then return nil, err end
    return out
end

local function validateSubstance(value, id)
    local percent = function(v) return checkNumber(v, 0, 100) end
    local out, err = checkFields(value, {
        label = function(v) return checkString(v, 64) end,
        puffsToAddict = function(v) return checkNumber(v, 1, 1000, true) end,
        startLevel = percent,
        decayPerMinute = function(v) return checkNumber(v, 0, 100) end,
        withdrawalBelow = percent,
        satietyAt = percent,
        excessDecayPerMinute = function(v) return checkNumber(v, 0, 100) end,
        overdoseAbove = percent,
        blackoutAt = function(v) return checkNumber(v, 1, 100) end,
        excessAfterBlackout = percent,
        blackoutSeconds = function(v) return checkNumber(v, 1, 600) end,
    }, id)
    if not out then return nil, err end

    -- Waking up at or above the blackout line would black the player out again on every use
    if out.excessAfterBlackout >= out.blackoutAt then return nil, id .. ".excessAfterBlackout" end
    if out.overdoseAbove >= out.blackoutAt then return nil, id .. ".overdoseAbove" end

    local tiers = value.withdrawalTiers
    if type(tiers) ~= "table" or #tiers ~= 3 then return nil, id .. ".withdrawalTiers" end

    out.withdrawalTiers = {}
    for index = 1, 3 do
        local tier = checkNumber(tiers[index], 0, 100)
        if not tier or (index > 1 and tier >= out.withdrawalTiers[index - 1]) then return nil, id .. ".withdrawalTiers" end
        if index == 1 and tier > out.withdrawalBelow then return nil, id .. ".withdrawalTiers" end
        out.withdrawalTiers[index] = tier
    end

    out.effects, err = validateSubstanceEffects(value.effects, id)
    if not out.effects then return nil, err end

    return out
end

local function validateSubstances(value)
    if type(value) ~= "table" then return nil, "substances" end

    local out = {}
    for _, id in ipairs({ "weed", "alcohol", "nicotine", "meth", "cocaine", "heroin" }) do
        local clean, err = validateSubstance(value[id], id)
        if not clean then return nil, err end
        out[id] = clean
    end
    return out
end

local function validateVector(value, name, limit)
    return checkFields(value, {
        x = function(v) return checkNumber(v, -limit, limit) end,
        y = function(v) return checkNumber(v, -limit, limit) end,
        z = function(v) return checkNumber(v, -limit, limit) end,
    }, name)
end

local function validateVisual(value, name)
    if type(value) ~= "table" then return nil, name end

    local anim, err = checkFields(value.anim, {
        dict = function(v) return checkString(v, 128) end,
        clip = function(v) return checkString(v, 128) end,
        flag = function(v) return checkNumber(v, 0, 65535, true) end,
    }, name .. ".anim")
    if not anim then return nil, err end

    local props = {}
    local list = value.props == nil and {} or value.props
    if type(list) ~= "table" or #list > 4 then return nil, name .. ".props" end

    for index, prop in ipairs(list) do
        local label = ("%s.props[%d]"):format(name, index)
        local clean
        clean, err = checkFields(prop, {
            model = function(v) return checkString(v, 64) end,
            bone = function(v) return checkNumber(v, 0, 100000, true) end,
        }, label)
        if not clean then return nil, err end

        local pos, rot
        pos, err = validateVector(prop.pos, label .. ".pos", 10)
        if not pos then return nil, err end
        rot, err = validateVector(prop.rot, label .. ".rot", 360)
        if not rot then return nil, err end

        clean.pos, clean.rot = pos, rot
        props[#props + 1] = clean
    end

    return { anim = anim, props = props }
end

local function validateProduct(value, name)
    if type(value) ~= "table" then return nil, name end
    if not PRODUCT_KINDS[value.kind] then return nil, name .. ".kind" end

    local out, err = checkFields(value, {
        substance = checkSubstanceId,
        kind = function(v) return v end,
        label = function(v) return checkString(v, 64) end,
        puffMs = function(v) return checkNumber(v, 250, 30000, true) end,
        puffs = makeOptional(function(v) return checkNumber(v, 1, 100, true) end),
        useMs = makeOptional(function(v) return checkNumber(v, 0, 30000, true) end),
        consumes = makeOptional(checkItemName),
        delaySeconds = makeOptional(function(v) return checkNumber(v, 0, 600, true) end),
    }, name)
    if not out then return nil, err end
    dropFalse(out)

    local gain
    gain, err = checkFields(value.gain, {
        puffs = function(v) return checkNumber(v, 0, 100, true) end,
        level = function(v) return checkNumber(v, 0, 100) end,
        excess = function(v) return checkNumber(v, 0, 100) end,
    }, name .. ".gain")
    if not gain then return nil, err end
    out.gain = gain

    if (out.kind == "single" or out.kind == "tool") and not out.puffs then return nil, name .. ".puffs" end
    if (out.kind == "tool" or out.kind == "grinder") and not out.consumes then return nil, name .. ".consumes" end

    if out.kind == "grinder" then
        local produces
        produces, err = checkFields(value.produces, {
            item = checkItemName,
            count = function(v) return checkNumber(v, 1, 100, true) end,
        }, name .. ".produces")
        if not produces then return nil, err end
        out.produces = produces
    end

    out.fallback, err = validateVisual(value.fallback, name .. ".fallback")
    if not out.fallback then return nil, err end

    if value.bzzz ~= nil then
        out.bzzz, err = validateVisual(value.bzzz, name .. ".bzzz")
        if not out.bzzz then return nil, err end
    end

    return out
end

local function validateMedicine(value, name)
    if type(value) ~= "table" then return nil, name end

    local out, err = checkFields(value, {
        substance = checkSubstanceId,
        kind = function(v) return (v == "legal" or v == "illegal") and v or nil end,
        label = function(v) return checkString(v, 64) end,
    }, name)
    if not out then return nil, err end

    if out.kind == "legal" then
        local legal
        legal, err = checkFields(value.legal, {
            doses = function(v) return checkNumber(v, 1, 20, true) end,
            minGapMinutes = function(v) return checkNumber(v, 0, 10000) end,
            maxGapMinutes = function(v) return checkNumber(v, 1, 10000) end,
        }, name .. ".legal")
        if not legal then return nil, err end
        if legal.maxGapMinutes < legal.minGapMinutes then return nil, name .. ".legal.maxGapMinutes" end

        local intensity = value.legal.intensity == nil and {} or value.legal.intensity
        if type(intensity) ~= "table" or #intensity > 20 then return nil, name .. ".legal.intensity" end

        legal.intensity = {}
        for index, factor in ipairs(intensity) do
            local clean = checkNumber(factor, 0, 1)
            if not clean then return nil, ("%s.legal.intensity[%d]"):format(name, index) end
            legal.intensity[index] = clean
        end

        out.legal = legal
    else
        out.sideEffectChance = checkNumber(value.sideEffectChance or 0, 0, 1)
        if not out.sideEffectChance then return nil, name .. ".sideEffectChance" end
    end

    return out
end

local function validateItemMap(value, check, section)
    if type(value) ~= "table" then return nil, section end

    local out, count = {}, 0
    for name, entry in pairs(value) do
        if not checkItemName(name) then return nil, section .. "." .. tostring(name) end

        local clean, err = check(entry, name)
        if not clean then return nil, err end

        out[name] = clean
        count = count + 1
        if count > 200 then return nil, section end
    end

    return out
end

local function validateShop(value, id)
    if type(value) ~= "table" then return nil, id end

    local out, err = checkFields(value, {
        enabled = checkBoolean,
        label = function(v) return checkString(v, 64) end,
        account = function(v) return (v == "cash" or v == "bank") and v or nil end,
        ped = function(v) return checkString(v or "", 64, true) end,
        dialog = makeOptional(checkBoolean),
        npcName = makeOptional(function(v) return checkString(v, 32, true) end),
    }, id)
    if not out then return nil, err end
    if out.dialog == false then out.dialog = nil end
    if out.npcName == false or out.npcName == "" then out.npcName = nil end

    if value.haggle ~= nil then
        out.haggle, err = checkFields(value.haggle, {
            patience = function(v) return checkNumber(v, 1, 10, true) end,
            insultFactor = function(v) return checkNumber(v, 0, 1) end,
            cooldownMinutes = function(v) return checkNumber(v, 0, 120) end,
        }, id .. ".haggle")
        if not out.haggle then return nil, err end

        local low, high = checkNumberRange(value.haggle.minFactor, 0.1, 1)
        if not low then return nil, id .. ".haggle.minFactor" end
        if out.haggle.insultFactor >= low then return nil, id .. ".haggle.insultFactor" end
        out.haggle.minFactor = { low, high }
    end

    if value.checkup ~= nil then
        out.checkup, err = checkFields(value.checkup, {
            price = function(v) return checkNumber(v, 0, 100000, true) end,
            seconds = function(v) return checkNumber(v, 1, 30) end,
            wrongChance = function(v) return checkNumber(v, 0, 1) end,
        }, id .. ".checkup")
        if not out.checkup then return nil, err end
    end

    if value.blip ~= nil then
        out.blip, err = checkFields(value.blip, {
            sprite = function(v) return checkNumber(v, 0, 1000, true) end,
            color = function(v) return checkNumber(v, 0, 100, true) end,
            scale = function(v) return checkNumber(v, 0.1, 3) end,
        }, id .. ".blip")
        if not out.blip then return nil, err end
    end

    out.locations, err = checkCoordList(value.locations, 0, 20, id .. ".locations")
    if not out.locations then return nil, err end

    local items = value.items == nil and {} or value.items
    if type(items) ~= "table" or #items > 50 then return nil, id .. ".items" end

    out.items = {}
    for index, row in ipairs(items) do
        local clean
        clean, err = checkFields(row, {
            item = checkItemName,
            price = function(v) return checkNumber(v, 0, 10000000, true) end,
            group = makeOptional(function(v) return v == "" and "" or checkItemName(v) end),
        }, ("%s.items[%d]"):format(id, index))
        if not clean then return nil, err end
        if clean.group == false or clean.group == "" then clean.group = nil end
        out.items[index] = clean
    end

    return out
end

local function validateDealer(value, name)
    if type(value) ~= "table" then return nil, name end

    local out, err = checkFields(value, {
        name = function(v) return checkString(v, 32) end,
        ped = function(v) return checkString(v, 64) end,
        weapon = function(v) return checkString(v, 64) end,
        patience = function(v) return checkNumber(v, 1, 10, true) end,
    }, name)
    if not out then return nil, err end

    if value.hours ~= nil then
        out.hours, err = checkFields(value.hours, {
            from = function(v) return checkNumber(v, 0, 23, true) end,
            to = function(v) return checkNumber(v, 0, 23, true) end,
        }, name .. ".hours")
        if not out.hours then return nil, err end
    end

    if value.number ~= nil and value.number ~= "" then
        out.number = checkString(value.number, 16)
        if not out.number or not out.number:match("^[%d%- ]+$") or not out.number:find("%d") then return nil, name .. ".number" end
    end

    if value.area ~= nil and value.area ~= "" then
        out.area = checkString(value.area, 32)
        if not out.area then return nil, name .. ".area" end
    end

    if value.startRating ~= nil then
        out.startRating = checkNumber(value.startRating, 1, 5)
        if not out.startRating then return nil, name .. ".startRating" end
    end

    if value.purity ~= nil and type(value.purity) == "table" and (tonumber(value.purity.max) or 0) > 0 then
        out.purity, err = checkFields(value.purity, {
            min = function(v) return checkNumber(v, 0, 100, true) end,
            max = function(v) return checkNumber(v, 1, 100, true) end,
        }, name .. ".purity")
        if not out.purity then return nil, err end
        if out.purity.max < out.purity.min then return nil, name .. ".purity.max" end
    end

    if value.crew ~= nil then
        out.crew, err = checkFields(value.crew, {
            count = function(v) return checkNumber(v, 0, 4, true) end,
            ped = function(v) return checkString(v, 64) end,
            weapon = function(v) return checkString(v, 64) end,
        }, name .. ".crew")
        if not out.crew then return nil, err end
    end

    out.meetPoints, err = checkCoordList(value.meetPoints, 1, 20, name .. ".meetPoints")
    if not out.meetPoints then return nil, err end

    local products = value.products
    if type(products) ~= "table" or #products < 1 or #products > 30 then return nil, name .. ".products" end

    out.products = {}
    for index, row in ipairs(products) do
        local label = ("%s.products[%d]"):format(name, index)
        local clean
        clean, err = checkFields(row, {
            item = checkItemName,
            basePrice = function(v) return checkNumber(v, 1, 10000000, true) end,
            insultFactor = function(v) return checkNumber(v, 0, 1) end,
        }, label)
        if not clean then return nil, err end

        local low, high = checkNumberRange(row.minFactor, 0.1, 1)
        if not low then return nil, label .. ".minFactor" end
        if clean.insultFactor >= low then return nil, label .. ".insultFactor" end
        clean.minFactor = { low, high }

        local aliases = row.aliases
        if type(aliases) ~= "table" or #aliases < 1 or #aliases > 10 then return nil, label .. ".aliases" end
        clean.aliases = {}
        for aliasIndex, alias in ipairs(aliases) do
            local text = checkString(alias, 24)
            if not text then return nil, ("%s.aliases[%d]"):format(label, aliasIndex) end
            clean.aliases[aliasIndex] = text:lower()
        end

        out.products[index] = clean
    end

    return out
end

local function validateDealerUnlocks(value)
    if value == nil then return lib.table.deepclone(LoadDefaultSettings("dealers").unlocks or {}) end
    if type(value) ~= "table" then return nil, "unlocks" end
    local dealerId = function(v) return checkString(v or "", 32, true) end

    local startContacts, err = checkItemList(value.startContacts == nil and {} or value.startContacts, 10, "unlocks.startContacts")
    if not startContacts then return nil, err end
    local out = { startContacts = startContacts, rex = {} }

    local rex = value.rex == nil and {} or value.rex
    if type(rex) ~= "table" or #rex > 10 then return nil, "unlocks.rex" end
    for index, step in ipairs(rex) do
        local clean, err = checkFields(step, {
            dealer = checkItemName,
            deals = function(v) return checkNumber(v, 0, 100000, true) end,
        }, ("unlocks.rex[%d]"):format(index))
        if not clean then return nil, err end
        out.rex[index] = clean
    end

    local doc, err = checkFields(value.doc or {}, {
        dealer = dealerId,
        withdrawalTier = function(v) return checkNumber(v or 0, 0, 3, true) end,
        pharmacyShop = dealerId,
        pharmacySpend = function(v) return checkNumber(v or 0, 0, 100000000, true) end,
        fromDealer = dealerId,
        fromDealerDeals = function(v) return checkNumber(v or 0, 0, 100000, true) end,
    }, "unlocks.doc")
    if not doc then return nil, err end
    out.doc = doc
    return out
end

local function validateDealers(value)
    if type(value) ~= "table" then return nil, "dealers" end

    local phone, err = checkFields(value.phone, {
        item = checkItemName,
        brand = function(v) return checkString(v, 12) end,
        batteryItem = checkItemName,
        simItem = checkItemName,
        simUsedItem = function(v) return checkItemName(v or "hype_sim_card_used") end,
        simBurnedItem = function(v) return checkItemName(v or "hype_sim_card_burned") end,
        powerbankItem = checkItemName,
        drainPerMinute = function(v) return checkNumber(v, 0, 100) end,
        vpnPrice = function(v) return checkNumber(v or 250, 0, 10000000, true) end,
        vpnAccount = function(v) return checkItemName(v or "bank") end,
        vpnHours = function(v) return checkNumber(v or 24, 1, 720) end,
        simUsedAfter = function(v) return checkNumber(v or 15, 1, 100000, true) end,
        simBurnedAfter = function(v) return checkNumber(v or 40, 1, 100000, true) end,
        simFreshMultiplier = function(v) return checkNumber(v or 1, 0, 20) end,
        simUsedMultiplier = function(v) return checkNumber(v or 1.5, 0, 20) end,
        simBurnedMultiplier = function(v) return checkNumber(v or 2.5, 0, 20) end,
    }, "phone")
    if not phone then return nil, err end
    if phone.simBurnedAfter < phone.simUsedAfter then return nil, "phone.simBurnedAfter" end

    local low, high = checkNumberRange(value.replyDelay, 0, 60)
    if not low then return nil, "replyDelay" end

    local payment
    payment, err = checkFields(value.payment, {
        type = function(v) return (v == "account" or v == "item") and v or nil end,
        name = checkItemName,
    }, "payment")
    if not payment then return nil, err end

    local out
    out, err = checkFields(value, {
        blockMinutes = function(v) return checkNumber(v, 1, 1440) end,
        hostileMinutes = function(v) return checkNumber(v, 1, 1440) end,
        meetMinutes = function(v) return checkNumber(v, 1, 1440) end,
        maxAmount = function(v) return checkNumber(v, 1, 100, true) end,
        vpnRiskPercent = function(v) return checkNumber(v or 0, 0, 100) end,
        vpnMessageRiskPercent = function(v) return checkNumber(v or 0, 0, 100) end,
        dispatch = checkBoolean,
    }, "dealers")
    if not out then return nil, err end

    out.phone, out.replyDelay, out.payment = phone, { low, high }, payment

    local list
    list, err = validateItemMap(value.list or {}, validateDealer, "list")
    if not list then return nil, err end

    local count = 0
    for _ in pairs(list) do count = count + 1 end
    if count > 30 then return nil, "list" end

    out.list = list

    out.unlocks, err = validateDealerUnlocks(value.unlocks)
    if not out.unlocks then return nil, err end
    return out
end

local function validateChat(value)
    if type(value) ~= "table" then return nil, "chat" end

    local out, err = checkFields(value, {
        enabled = checkBoolean,
        vpnMessageRiskPercent = function(v) return checkNumber(v, 0, 100) end,
        usernameMin = function(v) return checkNumber(v, 2, 8, true) end,
        usernameMax = function(v) return checkNumber(v, 2, 24, true) end,
        maxRoomsPerUser = function(v) return checkNumber(v, 0, 20, true) end,
        maxListings = function(v) return checkNumber(v, 0, 20, true) end,
        listingHours = function(v) return checkNumber(v, 1, 720) end,
        historyLimit = function(v) return checkNumber(v, 20, 500, true) end,
    }, "chat")
    if not out then return nil, err end
    if out.usernameMax < out.usernameMin then return nil, "chat.usernameMax" end

    local referral
    referral, err = checkFields(value.referral, {
        enabled = checkBoolean,
        price = function(v) return checkNumber(v, 0, 10000000, true) end,
        account = checkItemName,
        ped = function(v) return checkString(v or "", 64, true) end,
        codeHours = function(v) return checkNumber(v, 1, 720) end,
    }, "referral")
    if not referral then return nil, err end

    referral.locations, err = checkCoordList(value.referral.locations, 0, 10, "referral.locations")
    if not referral.locations then return nil, err end

    local rooms = value.fixedRooms == nil and {} or value.fixedRooms
    if type(rooms) ~= "table" or #rooms > 10 then return nil, "fixedRooms" end

    out.fixedRooms = {}
    local seen = {}
    for index, room in ipairs(rooms) do
        local clean
        clean, err = checkFields(room, {
            id = function(v)
                local id = checkString(v, 24)
                return id and id:match("^[%w_]+$") and id or nil
            end,
            name = function(v)
                local name = checkString(v, 24)
                return name and #name >= 3 and name or nil
            end,
        }, ("fixedRooms[%d]"):format(index))
        if not clean then return nil, err end
        if seen[clean.id] then return nil, ("fixedRooms[%d].id"):format(index) end
        if seen["name:" .. clean.name:lower()] then return nil, ("fixedRooms[%d].name"):format(index) end
        seen[clean.id] = true
        seen["name:" .. clean.name:lower()] = true
        out.fixedRooms[index] = clean
    end

    out.referral = referral
    return out
end

local VALIDATORS <const> = {
    general = validateGeneral,
    substances = validateSubstances,
    products = function(value) return validateItemMap(value, validateProduct, "products") end,
    medicines = function(value) return validateItemMap(value, validateMedicine, "medicines") end,
    shops = function(value) return validateItemMap(value, validateShop, "shops") end,
    dealers = validateDealers,
    chat = validateChat,
}

---@param section string settings section name
---@param value any untrusted settings payload
---@return table? clean, string? failedField
function ValidateSettings(section, value)
    local validator = VALIDATORS[section]
    if not validator then return nil, "section" end
    return validator(value)
end
