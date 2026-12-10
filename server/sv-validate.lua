local ITEM_PATTERN <const> = "^[%w_]+$"

local function num(value, min, max, integer)
    value = tonumber(value)
    if not value or value ~= value or value < min or value > max then return nil end
    if integer then
        if value ~= math.floor(value) then return nil end
        return math.tointeger(value)
    end
    return value
end

local function str(value, maxLength, allowEmpty)
    if type(value) ~= "string" then return nil end
    value = TrimString(value)
    if (#value == 0 and not allowEmpty) or #value > maxLength then return nil end
    return value
end

local function itemName(value)
    local name = str(value, 64)
    if not name or not name:match(ITEM_PATTERN) then return nil end
    return name
end

local function bool(value)
    if type(value) ~= "boolean" then return nil end
    return value
end

local function fields(value, checks, prefix)
    if type(value) ~= "table" then return nil, prefix end

    local out = {}
    for key, check in pairs(checks) do
        local result = check(value[key])
        if result == nil then return nil, prefix .. "." .. key end
        out[key] = result
    end
    return out
end

local function optional(check)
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

local function key(value)
    return fields(value, {
        control = function(v) return num(v, 0, 400, true) end,
        label = function(v) return str(v, 12) end,
    }, "key")
end

local function phoneHack(value)
    if value == nil then return lib.table.deepclone(LoadDefaultSettings("general").phoneHack) end

    local defaults = LoadDefaultSettings("general").phoneHack
    local out, err = fields(value, {
        enabled = bool,
        station = function(v) return str(v or defaults.station, 32) end,
        lives = function(v) return num(v, 1, 10, true) end,
        cooldownMinutes = function(v) return num(v, 0, 1440) end,
        minSeconds = function(v) return num(v, 0, 300) end,
    }, "phoneHack")
    if not out then return nil, err end

    local stages = value.stageSeconds == nil and defaults.stageSeconds or value.stageSeconds
    if type(stages) ~= "table" or #stages < 1 or #stages > 8 then return nil, "phoneHack.stageSeconds" end
    out.stageSeconds = {}
    for index, seconds in ipairs(stages) do
        local clean = num(seconds, 3, 60)
        if not clean then return nil, ("phoneHack.stageSeconds[%d]"):format(index) end
        out.stageSeconds[index] = clean
    end

    local monitor = value.monitor
    if type(monitor) ~= "table" or not monitor.screenDict then monitor = defaults.monitor end
    out.monitor, err = fields(monitor, {
        model = function(v) return str(v, 64) end,
        screenDict = function(v) return str(v, 64) end,
        screenTexture = function(v) return str(v, 64) end,
        keyboard = function(v) return str(v or "", 64, true) end,
        facesForward = function(v) return v == true end,
    }, "phoneHack.monitor")
    if not out.monitor then return nil, err end

    local jobs = value.jobs == nil and {} or value.jobs
    if type(jobs) ~= "table" or #jobs > 20 then return nil, "phoneHack.jobs" end
    out.jobs = {}
    for index, job in ipairs(jobs) do
        local name = itemName(job)
        if not name then return nil, ("phoneHack.jobs[%d]"):format(index) end
        out.jobs[index] = name
    end

    local locations = value.locations == nil and {} or value.locations
    if type(locations) ~= "table" or #locations > 20 then return nil, "phoneHack.locations" end
    out.locations = {}
    for index, location in ipairs(locations) do
        local clean
        clean, err = fields(location, {
            x = function(v) return num(v, -10000, 10000) end,
            y = function(v) return num(v, -10000, 10000) end,
            z = function(v) return num(v, -1000, 3000) end,
            w = function(v) return num(v or 0, -360, 360) end,
        }, ("phoneHack.locations[%d]"):format(index))
        if not clean then return nil, err end
        out.locations[index] = clean
    end
    return out
end

local function general(value)
    if type(value) ~= "table" then return nil, "general" end

    local keys = type(value.keys) == "table" and value.keys or {}
    local puff, drop = key(keys.puff), key(keys.drop)
    if not puff then return nil, "keys.puff" end
    if not drop then return nil, "keys.drop" end

    local session, err = fields(value.session, {
        allowInVehicle = bool,
        cancelOnRagdoll = bool,
        droppedPropSeconds = function(v) return num(v, 0, 300) end,
    }, "session")
    if not session then return nil, err end

    local interaction
    interaction, err = fields(value.interaction, {
        target = bool,
        distance = function(v) return num(v, 0.5, 10) end,
        maxDistance = function(v) return num(v, 0.5, 30) end,
    }, "interaction")
    if not interaction then return nil, err end
    if interaction.maxDistance < interaction.distance then return nil, "interaction.maxDistance" end

    local tests
    tests, err = fields(value.tests, {
        breathalyzerItem = itemName,
        drugTestItem = itemName,
        consentSeconds = function(v) return num(v, 3, 120) end,
        blowSeconds = function(v) return num(v or 4, 1, 20) end,
        swabSeconds = function(v) return num(v or 3, 1, 20) end,
        promillePerLevel = function(v) return num(v, 0, 1) end,
        promilleDecayPerMinute = function(v) return num(v, 0, 1) end,
        drugWindowMinutes = function(v) return num(v, 1, 1440) end,
    }, "tests")
    if not tests then return nil, err end

    local jobs = value.tests.jobs
    if type(jobs) ~= "table" or #jobs > 20 then return nil, "tests.jobs" end
    tests.jobs = {}
    for index, job in ipairs(jobs) do
        local name = itemName(job)
        if not name then return nil, ("tests.jobs[%d]"):format(index) end
        tests.jobs[index] = name
    end

    local out
    out, err = fields(value, {
        hudCommandSeconds = function(v) return num(v, 1, 60) end,
        tickSeconds = function(v) return num(v, 5, 600, true) end,
        saveMinutes = function(v) return num(v, 1, 60) end,
    }, "general")
    if not out then return nil, err end

    out.keys = { puff = puff, drop = drop }
    out.session = session
    out.interaction = interaction
    out.tests = tests

    out.phoneHack, err = phoneHack(value.phoneHack)
    if not out.phoneHack then return nil, err end
    return out
end

local function effectName(value)
    return str(value, 64, true)
end

local function secondsRange(value, least)
    if type(value) ~= "table" then return nil end
    local low, high = num(value[1], 0, 3600, true), num(value[2], 0, 3600, true)
    if not low or not high or low > high then return nil end
    if high > 0 and low < least then return nil end
    return { low, high }
end

local function effectAnim(value, label, timed)
    local checks = {
        dict = effectName,
        clip = effectName,
        flag = function(v) return num(v, 0, 65535, true) end,
        seconds = function(v) return num(v, 1, 60) end,
    }
    local out, err = fields(value, checks, label)
    if not out then return nil, err end

    if timed then
        out.every = secondsRange(value.every, out.dict ~= "" and 10 or 0)
        if not out.every then return nil, label .. ".every" end
    end
    return out
end

local function effectStage(value, label)
    local out, err = fields(value, {
        screen = effectName,
        walk = effectName,
    }, label)
    if not out then return nil, err end

    out.timecycle, err = fields(value.timecycle, {
        name = effectName,
        strength = function(v) return num(v, 0, 1) end,
    }, label .. ".timecycle")
    if not out.timecycle then return nil, err end

    out.shake, err = fields(value.shake, {
        type = effectName,
        amplitude = function(v) return num(v, 0, 5) end,
    }, label .. ".shake")
    if not out.shake then return nil, err end

    out.anim, err = effectAnim(value.anim, label .. ".anim", true)
    if not out.anim then return nil, err end

    out.falls = secondsRange(value.falls, 10)
    if not out.falls then return nil, label .. ".falls" end
    return out
end

local function blackoutStage(value, label)
    local out, err = fields(value, {
        screen = effectName,
        screenSeconds = function(v) return num(v, 0, 60) end,
    }, label)
    if not out then return nil, err end

    out.anim, err = effectAnim(value.anim, label .. ".anim", false)
    if not out.anim then return nil, err end
    return out
end

local function substanceEffects(value, id)
    local label = id .. ".effects"
    if type(value) ~= "table" then return nil, label end

    local out, err = {}, nil
    for _, stage in ipairs({ "withdrawal1", "withdrawal2", "withdrawal3", "overdose" }) do
        out[stage], err = effectStage(value[stage], label .. "." .. stage)
        if not out[stage] then return nil, err end
    end

    out.blackout, err = blackoutStage(value.blackout, label .. ".blackout")
    if not out.blackout then return nil, err end
    return out
end

local function substance(value, id)
    local percent = function(v) return num(v, 0, 100) end
    local out, err = fields(value, {
        label = function(v) return str(v, 64) end,
        puffsToAddict = function(v) return num(v, 1, 1000, true) end,
        startLevel = percent,
        decayPerMinute = function(v) return num(v, 0, 100) end,
        withdrawalBelow = percent,
        satietyAt = percent,
        excessDecayPerMinute = function(v) return num(v, 0, 100) end,
        overdoseAbove = percent,
        blackoutAt = function(v) return num(v, 1, 100) end,
        excessAfterBlackout = percent,
        blackoutSeconds = function(v) return num(v, 1, 600) end,
    }, id)
    if not out then return nil, err end

    -- Waking up at or above the blackout line would black the player out again on every use
    if out.excessAfterBlackout >= out.blackoutAt then return nil, id .. ".excessAfterBlackout" end
    if out.overdoseAbove >= out.blackoutAt then return nil, id .. ".overdoseAbove" end

    local tiers = value.withdrawalTiers
    if type(tiers) ~= "table" or #tiers ~= 3 then return nil, id .. ".withdrawalTiers" end

    out.withdrawalTiers = {}
    for index = 1, 3 do
        local tier = num(tiers[index], 0, 100)
        if not tier or (index > 1 and tier >= out.withdrawalTiers[index - 1]) then return nil, id .. ".withdrawalTiers" end
        if index == 1 and tier > out.withdrawalBelow then return nil, id .. ".withdrawalTiers" end
        out.withdrawalTiers[index] = tier
    end

    out.effects, err = substanceEffects(value.effects, id)
    if not out.effects then return nil, err end

    return out
end

local function substances(value)
    if type(value) ~= "table" then return nil, "substances" end

    local out = {}
    for _, id in ipairs({ "weed", "alcohol", "nicotine", "meth", "cocaine", "heroin" }) do
        local clean, err = substance(value[id], id)
        if not clean then return nil, err end
        out[id] = clean
    end
    return out
end

local function vector(value, name, limit)
    return fields(value, {
        x = function(v) return num(v, -limit, limit) end,
        y = function(v) return num(v, -limit, limit) end,
        z = function(v) return num(v, -limit, limit) end,
    }, name)
end

local function visual(value, name)
    if type(value) ~= "table" then return nil, name end

    local anim, err = fields(value.anim, {
        dict = function(v) return str(v, 128) end,
        clip = function(v) return str(v, 128) end,
        flag = function(v) return num(v, 0, 65535, true) end,
    }, name .. ".anim")
    if not anim then return nil, err end

    local props = {}
    local list = value.props == nil and {} or value.props
    if type(list) ~= "table" or #list > 4 then return nil, name .. ".props" end

    for index, prop in ipairs(list) do
        local label = ("%s.props[%d]"):format(name, index)
        local clean
        clean, err = fields(prop, {
            model = function(v) return str(v, 64) end,
            bone = function(v) return num(v, 0, 100000, true) end,
        }, label)
        if not clean then return nil, err end

        local pos, rot
        pos, err = vector(prop.pos, label .. ".pos", 10)
        if not pos then return nil, err end
        rot, err = vector(prop.rot, label .. ".rot", 360)
        if not rot then return nil, err end

        clean.pos, clean.rot = pos, rot
        props[#props + 1] = clean
    end

    return { anim = anim, props = props }
end

local KINDS <const> = { single = true, tool = true, edible = true, grinder = true }

local function product(value, name)
    if type(value) ~= "table" then return nil, name end
    if not KINDS[value.kind] then return nil, name .. ".kind" end

    local out, err = fields(value, {
        substance = function(v) return GetSettings("substances")[v] and v or nil end,
        kind = function(v) return v end,
        label = function(v) return str(v, 64) end,
        puffMs = function(v) return num(v, 250, 30000, true) end,
        puffs = optional(function(v) return num(v, 1, 100, true) end),
        useMs = optional(function(v) return num(v, 0, 30000, true) end),
        consumes = optional(itemName),
        delaySeconds = optional(function(v) return num(v, 0, 600, true) end),
    }, name)
    if not out then return nil, err end
    dropFalse(out)

    local gain
    gain, err = fields(value.gain, {
        puffs = function(v) return num(v, 0, 100, true) end,
        level = function(v) return num(v, 0, 100) end,
        excess = function(v) return num(v, 0, 100) end,
    }, name .. ".gain")
    if not gain then return nil, err end
    out.gain = gain

    if (out.kind == "single" or out.kind == "tool") and not out.puffs then return nil, name .. ".puffs" end
    if (out.kind == "tool" or out.kind == "grinder") and not out.consumes then return nil, name .. ".consumes" end

    if out.kind == "grinder" then
        local produces
        produces, err = fields(value.produces, {
            item = itemName,
            count = function(v) return num(v, 1, 100, true) end,
        }, name .. ".produces")
        if not produces then return nil, err end
        out.produces = produces
    end

    out.fallback, err = visual(value.fallback, name .. ".fallback")
    if not out.fallback then return nil, err end

    if value.bzzz ~= nil then
        out.bzzz, err = visual(value.bzzz, name .. ".bzzz")
        if not out.bzzz then return nil, err end
    end

    return out
end

local function medicine(value, name)
    if type(value) ~= "table" then return nil, name end

    local out, err = fields(value, {
        substance = function(v) return GetSettings("substances")[v] and v or nil end,
        kind = function(v) return (v == "legal" or v == "illegal") and v or nil end,
        label = function(v) return str(v, 64) end,
    }, name)
    if not out then return nil, err end

    if out.kind == "legal" then
        local legal
        legal, err = fields(value.legal, {
            doses = function(v) return num(v, 1, 20, true) end,
            minGapMinutes = function(v) return num(v, 0, 10000) end,
            maxGapMinutes = function(v) return num(v, 1, 10000) end,
        }, name .. ".legal")
        if not legal then return nil, err end
        if legal.maxGapMinutes < legal.minGapMinutes then return nil, name .. ".legal.maxGapMinutes" end

        local intensity = value.legal.intensity == nil and {} or value.legal.intensity
        if type(intensity) ~= "table" or #intensity > 20 then return nil, name .. ".legal.intensity" end

        legal.intensity = {}
        for index, factor in ipairs(intensity) do
            local clean = num(factor, 0, 1)
            if not clean then return nil, ("%s.legal.intensity[%d]"):format(name, index) end
            legal.intensity[index] = clean
        end

        out.legal = legal
    else
        out.sideEffectChance = num(value.sideEffectChance or 0, 0, 1)
        if not out.sideEffectChance then return nil, name .. ".sideEffectChance" end
    end

    return out
end

local function itemMap(value, check, section)
    if type(value) ~= "table" then return nil, section end

    local out, count = {}, 0
    for name, entry in pairs(value) do
        if not itemName(name) then return nil, section .. "." .. tostring(name) end

        local clean, err = check(entry, name)
        if not clean then return nil, err end

        out[name] = clean
        count = count + 1
        if count > 200 then return nil, section end
    end

    return out
end

local function shop(value, id)
    if type(value) ~= "table" then return nil, id end

    local out, err = fields(value, {
        enabled = bool,
        label = function(v) return str(v, 64) end,
        account = function(v) return (v == "cash" or v == "bank") and v or nil end,
        ped = function(v) return str(v or "", 64, true) end,
        dialog = optional(bool),
        npcName = optional(function(v) return str(v, 32, true) end),
    }, id)
    if not out then return nil, err end
    if out.dialog == false then out.dialog = nil end
    if out.npcName == false or out.npcName == "" then out.npcName = nil end

    if value.haggle ~= nil then
        out.haggle, err = fields(value.haggle, {
            patience = function(v) return num(v, 1, 10, true) end,
            insultFactor = function(v) return num(v, 0, 1) end,
            cooldownMinutes = function(v) return num(v, 0, 120) end,
        }, id .. ".haggle")
        if not out.haggle then return nil, err end

        local factor = value.haggle.minFactor
        local low, high = type(factor) == "table" and num(factor[1], 0.1, 1), type(factor) == "table" and num(factor[2], 0.1, 1)
        if not low or not high or high < low then return nil, id .. ".haggle.minFactor" end
        if out.haggle.insultFactor >= low then return nil, id .. ".haggle.insultFactor" end
        out.haggle.minFactor = { low, high }
    end

    if value.checkup ~= nil then
        out.checkup, err = fields(value.checkup, {
            price = function(v) return num(v, 0, 100000, true) end,
            seconds = function(v) return num(v, 1, 30) end,
            wrongChance = function(v) return num(v, 0, 1) end,
        }, id .. ".checkup")
        if not out.checkup then return nil, err end
    end

    if value.blip ~= nil then
        out.blip, err = fields(value.blip, {
            sprite = function(v) return num(v, 0, 1000, true) end,
            color = function(v) return num(v, 0, 100, true) end,
            scale = function(v) return num(v, 0.1, 3) end,
        }, id .. ".blip")
        if not out.blip then return nil, err end
    end

    local locations = value.locations == nil and {} or value.locations
    if type(locations) ~= "table" or #locations > 20 then return nil, id .. ".locations" end

    out.locations = {}
    for index, location in ipairs(locations) do
        local clean
        clean, err = fields(location, {
            x = function(v) return num(v, -10000, 10000) end,
            y = function(v) return num(v, -10000, 10000) end,
            z = function(v) return num(v, -1000, 3000) end,
            w = function(v) return num(v or 0, -360, 360) end,
        }, ("%s.locations[%d]"):format(id, index))
        if not clean then return nil, err end
        out.locations[index] = clean
    end

    local items = value.items == nil and {} or value.items
    if type(items) ~= "table" or #items > 50 then return nil, id .. ".items" end

    out.items = {}
    for index, row in ipairs(items) do
        local clean
        clean, err = fields(row, {
            item = itemName,
            price = function(v) return num(v, 0, 10000000, true) end,
            group = optional(function(v) return v == "" and "" or itemName(v) end),
        }, ("%s.items[%d]"):format(id, index))
        if not clean then return nil, err end
        if clean.group == false or clean.group == "" then clean.group = nil end
        out.items[index] = clean
    end

    return out
end

local function dealer(value, name)
    if type(value) ~= "table" then return nil, name end

    local out, err = fields(value, {
        name = function(v) return str(v, 32) end,
        ped = function(v) return str(v, 64) end,
        weapon = function(v) return str(v, 64) end,
        patience = function(v) return num(v, 1, 10, true) end,
    }, name)
    if not out then return nil, err end

    if value.hours ~= nil then
        out.hours, err = fields(value.hours, {
            from = function(v) return num(v, 0, 23, true) end,
            to = function(v) return num(v, 0, 23, true) end,
        }, name .. ".hours")
        if not out.hours then return nil, err end
    end

    if value.number ~= nil and value.number ~= "" then
        out.number = str(value.number, 16)
        if not out.number or not out.number:match("^[%d%- ]+$") or not out.number:find("%d") then return nil, name .. ".number" end
    end

    if value.area ~= nil and value.area ~= "" then
        out.area = str(value.area, 32)
        if not out.area then return nil, name .. ".area" end
    end

    if value.startRating ~= nil then
        out.startRating = num(value.startRating, 1, 5)
        if not out.startRating then return nil, name .. ".startRating" end
    end

    if value.purity ~= nil and type(value.purity) == "table" and (tonumber(value.purity.max) or 0) > 0 then
        out.purity, err = fields(value.purity, {
            min = function(v) return num(v, 0, 100, true) end,
            max = function(v) return num(v, 1, 100, true) end,
        }, name .. ".purity")
        if not out.purity then return nil, err end
        if out.purity.max < out.purity.min then return nil, name .. ".purity.max" end
    end

    if value.crew ~= nil then
        out.crew, err = fields(value.crew, {
            count = function(v) return num(v, 0, 4, true) end,
            ped = function(v) return str(v, 64) end,
            weapon = function(v) return str(v, 64) end,
        }, name .. ".crew")
        if not out.crew then return nil, err end
    end

    local points = value.meetPoints
    if type(points) ~= "table" or #points < 1 or #points > 20 then return nil, name .. ".meetPoints" end

    out.meetPoints = {}
    for index, point in ipairs(points) do
        local clean
        clean, err = fields(point, {
            x = function(v) return num(v, -10000, 10000) end,
            y = function(v) return num(v, -10000, 10000) end,
            z = function(v) return num(v, -1000, 3000) end,
            w = function(v) return num(v or 0, -360, 360) end,
        }, ("%s.meetPoints[%d]"):format(name, index))
        if not clean then return nil, err end
        out.meetPoints[index] = clean
    end

    local products = value.products
    if type(products) ~= "table" or #products < 1 or #products > 30 then return nil, name .. ".products" end

    out.products = {}
    for index, row in ipairs(products) do
        local label = ("%s.products[%d]"):format(name, index)
        local clean
        clean, err = fields(row, {
            item = itemName,
            basePrice = function(v) return num(v, 1, 10000000, true) end,
            insultFactor = function(v) return num(v, 0, 1) end,
        }, label)
        if not clean then return nil, err end

        local factor = row.minFactor
        local low, high = type(factor) == "table" and num(factor[1], 0.1, 1), type(factor) == "table" and num(factor[2], 0.1, 1)
        if not low or not high or high < low then return nil, label .. ".minFactor" end
        if clean.insultFactor >= low then return nil, label .. ".insultFactor" end
        clean.minFactor = { low, high }

        local aliases = row.aliases
        if type(aliases) ~= "table" or #aliases < 1 or #aliases > 10 then return nil, label .. ".aliases" end
        clean.aliases = {}
        for aliasIndex, alias in ipairs(aliases) do
            local text = str(alias, 24)
            if not text then return nil, ("%s.aliases[%d]"):format(label, aliasIndex) end
            clean.aliases[aliasIndex] = text:lower()
        end

        out.products[index] = clean
    end

    return out
end

local function dealerUnlocks(value)
    if value == nil then return lib.table.deepclone(LoadDefaultSettings("dealers").unlocks or {}) end
    if type(value) ~= "table" then return nil, "unlocks" end
    local dealerId = function(v) return str(v or "", 32, true) end

    local start = value.startContacts == nil and {} or value.startContacts
    if type(start) ~= "table" or #start > 10 then return nil, "unlocks.startContacts" end
    local out = { startContacts = {}, rex = {} }
    for index, id in ipairs(start) do
        local clean = itemName(id)
        if not clean then return nil, ("unlocks.startContacts[%d]"):format(index) end
        out.startContacts[index] = clean
    end

    local rex = value.rex == nil and {} or value.rex
    if type(rex) ~= "table" or #rex > 10 then return nil, "unlocks.rex" end
    for index, step in ipairs(rex) do
        local clean, err = fields(step, {
            dealer = itemName,
            deals = function(v) return num(v, 0, 100000, true) end,
        }, ("unlocks.rex[%d]"):format(index))
        if not clean then return nil, err end
        out.rex[index] = clean
    end

    local doc, err = fields(value.doc or {}, {
        dealer = dealerId,
        withdrawalTier = function(v) return num(v or 0, 0, 3, true) end,
        pharmacyShop = dealerId,
        pharmacySpend = function(v) return num(v or 0, 0, 100000000, true) end,
        fromDealer = dealerId,
        fromDealerDeals = function(v) return num(v or 0, 0, 100000, true) end,
    }, "unlocks.doc")
    if not doc then return nil, err end
    out.doc = doc
    return out
end

local function dealers(value)
    if type(value) ~= "table" then return nil, "dealers" end

    local phone, err = fields(value.phone, {
        item = itemName,
        brand = function(v) return str(v, 12) end,
        batteryItem = itemName,
        simItem = itemName,
        simUsedItem = function(v) return itemName(v or "hype_sim_card_used") end,
        simBurnedItem = function(v) return itemName(v or "hype_sim_card_burned") end,
        powerbankItem = itemName,
        drainPerMinute = function(v) return num(v, 0, 100) end,
        vpnPrice = function(v) return num(v or 250, 0, 10000000, true) end,
        vpnAccount = function(v) return itemName(v or "bank") end,
        vpnHours = function(v) return num(v or 24, 1, 720) end,
        simUsedAfter = function(v) return num(v or 15, 1, 100000, true) end,
        simBurnedAfter = function(v) return num(v or 40, 1, 100000, true) end,
        simFreshMultiplier = function(v) return num(v or 1, 0, 20) end,
        simUsedMultiplier = function(v) return num(v or 1.5, 0, 20) end,
        simBurnedMultiplier = function(v) return num(v or 2.5, 0, 20) end,
    }, "phone")
    if not phone then return nil, err end
    if phone.simBurnedAfter < phone.simUsedAfter then return nil, "phone.simBurnedAfter" end

    local delay = value.replyDelay
    local low, high = type(delay) == "table" and num(delay[1], 0, 60), type(delay) == "table" and num(delay[2], 0, 60)
    if not low or not high or high < low then return nil, "replyDelay" end

    local payment
    payment, err = fields(value.payment, {
        type = function(v) return (v == "account" or v == "item") and v or nil end,
        name = itemName,
    }, "payment")
    if not payment then return nil, err end

    local out
    out, err = fields(value, {
        blockMinutes = function(v) return num(v, 1, 1440) end,
        hostileMinutes = function(v) return num(v, 1, 1440) end,
        meetMinutes = function(v) return num(v, 1, 1440) end,
        maxAmount = function(v) return num(v, 1, 100, true) end,
        vpnRiskPercent = function(v) return num(v or 0, 0, 100) end,
        vpnMessageRiskPercent = function(v) return num(v or 0, 0, 100) end,
        dispatch = bool,
    }, "dealers")
    if not out then return nil, err end

    out.phone, out.replyDelay, out.payment = phone, { low, high }, payment

    local list
    list, err = itemMap(value.list or {}, dealer, "list")
    if not list then return nil, err end

    local count = 0
    for _ in pairs(list) do count = count + 1 end
    if count > 30 then return nil, "list" end

    out.list = list

    out.unlocks, err = dealerUnlocks(value.unlocks)
    if not out.unlocks then return nil, err end
    return out
end

local function chat(value)
    if type(value) ~= "table" then return nil, "chat" end

    local out, err = fields(value, {
        enabled = bool,
        vpnMessageRiskPercent = function(v) return num(v, 0, 100) end,
        usernameMin = function(v) return num(v, 2, 8, true) end,
        usernameMax = function(v) return num(v, 2, 24, true) end,
        maxRoomsPerUser = function(v) return num(v, 0, 20, true) end,
        maxListings = function(v) return num(v, 0, 20, true) end,
        listingHours = function(v) return num(v, 1, 720) end,
        historyLimit = function(v) return num(v, 20, 500, true) end,
    }, "chat")
    if not out then return nil, err end
    if out.usernameMax < out.usernameMin then return nil, "chat.usernameMax" end

    local referral
    referral, err = fields(value.referral, {
        enabled = bool,
        price = function(v) return num(v, 0, 10000000, true) end,
        account = itemName,
        ped = function(v) return str(v or "", 64, true) end,
        codeHours = function(v) return num(v, 1, 720) end,
    }, "referral")
    if not referral then return nil, err end

    local locations = value.referral.locations == nil and {} or value.referral.locations
    if type(locations) ~= "table" or #locations > 10 then return nil, "referral.locations" end

    referral.locations = {}
    for index, location in ipairs(locations) do
        local clean
        clean, err = fields(location, {
            x = function(v) return num(v, -10000, 10000) end,
            y = function(v) return num(v, -10000, 10000) end,
            z = function(v) return num(v, -1000, 3000) end,
            w = function(v) return num(v or 0, -360, 360) end,
        }, ("referral.locations[%d]"):format(index))
        if not clean then return nil, err end
        referral.locations[index] = clean
    end

    local rooms = value.fixedRooms == nil and {} or value.fixedRooms
    if type(rooms) ~= "table" or #rooms > 10 then return nil, "fixedRooms" end

    out.fixedRooms = {}
    local seen = {}
    for index, room in ipairs(rooms) do
        local clean
        clean, err = fields(room, {
            id = function(v)
                local id = str(v, 24)
                return id and id:match("^[%w_]+$") and id or nil
            end,
            name = function(v)
                local name = str(v, 24)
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

local validators <const> = {
    general = general,
    substances = substances,
    products = function(value) return itemMap(value, product, "products") end,
    medicines = function(value) return itemMap(value, medicine, "medicines") end,
    shops = function(value) return itemMap(value, shop, "shops") end,
    dealers = dealers,
    chat = chat,
}

function ValidateSettings(section, value)
    local validator = validators[section]
    if not validator then return nil, "section" end
    return validator(value)
end
