local DRAIN_TICK_SECONDS <const> = 15

local openPhones = {}

local function phoneSettings()
    return GetSettings("dealers").phone
end

local SERIAL_CHARS <const> = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
local PROFILE_COLORS <const> = { "#e8710a", "#1a73e8", "#d93025", "#188038", "#9334e6", "#007b83", "#5f6368" }

local profiles = {}

local function newSerial()
    for _ = 1, 10 do
        local chars = { "H", "X" }
        for index = 3, 10 do
            local at = math.random(#SERIAL_CHARS)
            chars[index] = SERIAL_CHARS:sub(at, at)
        end

        local serial = table.concat(chars)
        local ok, inserted = pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_phones (serial) VALUES (?)", { serial })
        if ok and inserted == 1 then return serial end
    end
end

local function loadProfile(serial)
    if profiles[serial] then return profiles[serial] end

    local ok, row = pcall(MySQL.single.await, "SELECT profile_name, profile_color FROM hype_addictions_phones WHERE serial = ?", { serial })
    local profile = { name = ok and row and row.profile_name or nil, color = ok and row and row.profile_color or nil }
    profiles[serial] = profile
    return profile
end

function CountOpenPhones()
    local count = 0
    for _ in pairs(openPhones) do count = count + 1 end
    return count
end

local PIN_ATTEMPTS <const> = 5
local LOCKOUT_SECONDS <const> = 60
local GRACE_SECONDS <const> = 120
local WALLPAPERS <const> = { aurora = true, ember = true, ocean = true, forest = true, mono = true, dusk = true }

local setups = {}
local grace = {}

local function setupOf(serial)
    if setups[serial] then return setups[serial] end

    local ok, row = pcall(MySQL.single.await, "SELECT done, pin, wallpaper, failed, locked_until FROM hype_addictions_phone_setup WHERE serial = ?", { serial })
    local setup
    if ok and row then
        setup = {
            done = ToBoolean(row.done),
            pin = row.pin,
            wallpaper = WALLPAPERS[row.wallpaper] and row.wallpaper or "aurora",
            failed = tonumber(row.failed) or 0,
            lockedUntil = tonumber(row.locked_until) or 0,
        }
    else
        setup = { done = true, wallpaper = "aurora", failed = 0, lockedUntil = 0 }
    end

    setups[serial] = setup
    return setup
end

local function saveSetup(serial)
    local setup = setups[serial]
    if not setup then return end
    MySQL.insert([[INSERT INTO hype_addictions_phone_setup (serial, done, pin, wallpaper, failed, locked_until) VALUES (?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE done = VALUES(done), pin = VALUES(pin), wallpaper = VALUES(wallpaper), failed = VALUES(failed), locked_until = VALUES(locked_until)]],
        { serial, setup.done and 1 or 0, setup.pin, setup.wallpaper, setup.failed, setup.lockedUntil })
end

local function pinHash(serial, pin)
    return tostring(GetHashKey(("hype-phone:%s:%s"):format(serial, pin)))
end

function PhoneHasPin(serial)
    local setup = setupOf(serial)
    return setup.done and setup.pin ~= nil
end

function CrackPhonePin(serial)
    local setup = setupOf(serial)
    if not setup.pin then return nil end
    for value = 0, 9999 do
        local pin = ("%04d"):format(value)
        if pinHash(serial, pin) == setup.pin then return pin end
    end
end

local function validPin(value)
    return type(value) == "string" and value:match("^%d%d%d%d$") or nil
end

local function setupPayload(setup, unlocked)
    return {
        done = setup.done,
        locked = setup.done and setup.pin ~= nil and not unlocked,
        hasPin = setup.pin ~= nil,
        wallpaper = setup.wallpaper,
        lockSeconds = math.max(0, setup.lockedUntil - os.time()),
    }
end

function IsPhoneUnlocked(source)
    local phone = openPhones[source]
    return phone ~= nil and phone.unlocked == true
end

function GetPhoneSerial(source)
    local phone = openPhones[source]
    return phone and phone.unlocked and phone.metadata.serial or nil
end

function GetPhoneProfile(source)
    local serial = GetPhoneSerial(source)
    return serial and loadProfile(serial) or {}
end

local function simTaken(number)
    -- SIMs issued before the registry existed only show up in the SMS history
    local plain = number:gsub("%D", "")
    local ok, used = pcall(MySQL.scalar.await, "SELECT 1 FROM hype_addictions_sms WHERE sender = ? OR receiver = ? LIMIT 1", { plain, plain })
    if ok and used then return true end
    local claimed, rows = pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_sims (number) VALUES (?)", { number })
    return not claimed or (tonumber(rows) or 0) == 0
end

local function newSimNumber()
    for _ = 1, 40 do
        local number = ("555-%04d"):format(math.random(0, 9999))
        if not IsDealerNumber(number) and not simTaken(number) then return number end
    end
    return nil
end

AddEventHandler("hype-addictions:server:ready", function()
    pcall(MySQL.query.await, "CREATE TABLE IF NOT EXISTS `hype_addictions_sims` (`number` VARCHAR(16) NOT NULL PRIMARY KEY, " ..
        "`created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)")
end)

local function simLevel(uses)
    local settings = phoneSettings()
    uses = tonumber(uses) or 0
    if uses >= (tonumber(settings.simBurnedAfter) or 40) then
        return { name = "burned", multiplier = tonumber(settings.simBurnedMultiplier) or 2.5 }
    elseif uses >= (tonumber(settings.simUsedAfter) or 15) then
        return { name = "used", multiplier = tonumber(settings.simUsedMultiplier) or 1.5 }
    end
    return { name = "fresh", multiplier = tonumber(settings.simFreshMultiplier) or 1.0 }
end

local function simItemOf(level)
    local settings = phoneSettings()
    if level == "burned" then return settings.simBurnedItem or "hype_sim_card_burned" end
    if level == "used" then return settings.simUsedItem or "hype_sim_card_used" end
    return settings.simItem
end

local function simItemLevel(name)
    for _, level in ipairs({ "fresh", "used", "burned" }) do
        if simItemOf(level) == name then return level end
    end
end

local function simText(number, uses)
    return locale("phone_meta_sim_level", number, locale("sim_level_" .. simLevel(uses).name))
end

local function describe(metadata)
    local parts = {}
    if metadata.serial then parts[#parts + 1] = locale("phone_meta_serial", metadata.serial) end
    parts[#parts + 1] = metadata.battery and locale("phone_meta_battery", math.floor(metadata.battery)) or locale("phone_meta_no_battery")
    parts[#parts + 1] = metadata.sim and simText(metadata.sim, metadata.simUses) or locale("phone_meta_no_sim")
    metadata.description = table.concat(parts, " | ")
    return metadata
end

function GetPhoneSim(source)
    local phone = openPhones[source]
    return phone and phone.metadata.sim or nil
end

function GetOpenPhoneSources()
    local list = {}
    for source, phone in pairs(openPhones) do
        if phone.metadata.serial and phone.unlocked then list[source] = phone.metadata.serial end
    end
    return list
end

function IsPhoneOpenServer(source)
    return openPhones[source] ~= nil
end

--- Finds the open phone in the inventory by its serial (it may have moved slots). nil when it was given away or dropped
local function heldSlot(source, serial)
    local phone = openPhones[source]
    if not phone then return nil end
    serial = serial or phone.metadata.serial

    for _, entry in ipairs(exports['hype-core']:GetItemSlots(source, phoneSettings().item)) do
        if (entry.metadata or {}).serial == serial then
            phone.slot = entry.slot
            return entry.slot
        end
    end
    return nil
end

local function savePhone(source)
    local phone = openPhones[source]
    if not phone then return true end

    local slot = heldSlot(source)
    if not slot then return false end
    exports['hype-core']:SetItemMetadata(source, slot, describe(lib.table.deepclone(phone.metadata)))
    return true
end

--- Closes the phone when it is no longer in the inventory, so its SIM and battery can't be taken out twice
local function closeIfGone(source)
    if heldSlot(source) then return false end
    openPhones[source] = nil
    TriggerEvent("hype-addictions:server:phone-lost", source)
    TriggerClientEvent("hype-addictions:client:phone-off", source, "phone_gone")
    return true
end

local function pushHardware(source)
    local phone = openPhones[source]
    if not phone then return end
    TriggerClientEvent("hype-addictions:client:phone-hardware", source, {
        battery = phone.metadata.battery,
        sim = phone.metadata.sim,
        simLevel = phone.metadata.sim and simLevel(phone.metadata.simUses).name or nil,
    })
end

function PhoneTipOff(source, percent)
    local multiplier = 1.0
    local phone = openPhones[source]

    if phone and phone.metadata.sim then
        local before = simLevel(phone.metadata.simUses)
        multiplier = before.multiplier
        phone.metadata.simUses = (tonumber(phone.metadata.simUses) or 0) + 1

        local after = simLevel(phone.metadata.simUses)
        if after.name ~= before.name then
            Notify(source, locale("notify_sim_level_" .. after.name), "inform")
            pushHardware(source)
        end
    end

    if not GetSettings("dealers").dispatch or IsVpnOn(source) then return false end

    local chance = math.min(100, math.max(0, (tonumber(percent) or 0) * multiplier))
    return math.random() * 100 < chance
end

function UsePhone(source, slot, metadata)
    metadata = lib.table.deepclone(type(metadata) == "table" and metadata or {})

    if openPhones[source] then return end
    if metadata.battery == nil then return Notify(source, locale("notify_phone_no_battery"), "error") end
    if (tonumber(metadata.battery) or 0) <= 0 then return Notify(source, locale("notify_phone_battery_dead"), "error") end

    if not metadata.serial then
        metadata.serial = newSerial()
        if not metadata.serial then return Notify(source, locale("error_database"), "error") end
        exports['hype-core']:SetItemMetadata(source, slot, describe(lib.table.deepclone(metadata)))
        setups[metadata.serial] = { done = false, wallpaper = "aurora", failed = 0, lockedUntil = 0 }
        saveSetup(metadata.serial)
    end

    local setup = setupOf(metadata.serial)
    local unlocked = setup.done and setup.pin == nil
    local recent = grace[metadata.serial]
    if setup.done and not unlocked and recent and recent.key == exports['hype-core']:GetPlayerIdentifier(source)
        and os.time() - recent.at <= GRACE_SECONDS then
        unlocked = true
    end

    openPhones[source] = { slot = slot, metadata = metadata, unlocked = unlocked }
    TriggerClientEvent("hype-addictions:client:phone-open", source, OpenPhonePayload(source))
end

function OpenPhonePayload(source)
    local phone = openPhones[source]
    if not phone then return nil end

    local metadata = phone.metadata
    local profile = loadProfile(metadata.serial)
    return {
        battery = metadata.battery,
        sim = metadata.sim,
        simLevel = metadata.sim and simLevel(metadata.simUses).name or nil,
        serial = metadata.serial,
        profile = { name = profile.name or false, color = profile.color or false },
        setup = setupPayload(setupOf(metadata.serial), phone.unlocked == true),
    }
end

local function phoneWithout(source, field)
    local open = openPhones[source]
    if open and open.metadata[field] == nil then
        return { slot = open.slot, metadata = open.metadata, open = true }
    end

    for _, entry in ipairs(exports['hype-core']:GetItemSlots(source, phoneSettings().item)) do
        local metadata = entry.metadata or {}
        if metadata[field] == nil and not (open and open.slot == entry.slot) and (entry.count or 1) == 1 then
            return { slot = entry.slot, metadata = lib.table.deepclone(metadata), open = false }
        end
    end
end

local function fit(source, target, field, value, extra)
    local metadata = target.open and openPhones[source].metadata or target.metadata
    metadata[field] = value
    for key, extraValue in pairs(extra or {}) do metadata[key] = extraValue end

    if target.open then
        savePhone(source)
        pushHardware(source)
    else
        exports['hype-core']:SetItemMetadata(source, target.slot, describe(target.metadata))
    end
end

local function useBattery(source, slot, metadata)
    local target = phoneWithout(source, "battery")
    if not target then return Notify(source, locale("notify_no_phone_for_battery"), "error") end

    local charge = tonumber(metadata and metadata.charge) or 100
    if not exports['hype-core']:RemoveItem(source, phoneSettings().batteryItem, 1, slot) then return end

    fit(source, target, "battery", math.max(0, math.min(100, charge)))
    Notify(source, locale("notify_phone_battery_installed", math.floor(charge)), "success")
end

local function useSim(source, name, level, slot, metadata)
    local target = phoneWithout(source, "sim")
    if not target then return Notify(source, locale("notify_no_phone_for_sim"), "error") end

    local number = type(metadata) == "table" and type(metadata.number) == "string" and metadata.number or newSimNumber()
    if not number then return Notify(source, locale("error_database"), "error") end
    -- SIMs handed out before the registry existed: claim their number now so it is never issued again
    pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_sims (number) VALUES (?)", { number })
    local settings = phoneSettings()
    local baseline = level == "burned" and (tonumber(settings.simBurnedAfter) or 40)
        or level == "used" and (tonumber(settings.simUsedAfter) or 15)
        or 0
    local uses = type(metadata) == "table" and tonumber(metadata.uses) and math.max(0, math.floor(tonumber(metadata.uses))) or baseline
    if not exports['hype-core']:RemoveItem(source, name, 1, slot) then return end

    fit(source, target, "sim", number, { simUses = uses })
    Notify(source, locale("notify_phone_sim_installed", number) .. " (" .. locale("sim_level_" .. simLevel(uses).name) .. ")", "success")
end

local function usePowerbank(source, slot)
    local open = openPhones[source]
    local target

    if open and open.metadata.battery ~= nil and open.metadata.battery < 100 then
        target = { slot = open.slot, metadata = open.metadata, open = true }
    else
        local lowest
        for _, entry in ipairs(exports['hype-core']:GetItemSlots(source, phoneSettings().item)) do
            local battery = entry.metadata and tonumber(entry.metadata.battery)
            if battery and battery < 100 and (not lowest or battery < lowest.battery) and not (open and open.slot == entry.slot) then
                lowest = { slot = entry.slot, metadata = lib.table.deepclone(entry.metadata), battery = battery }
            end
        end
        if lowest then target = { slot = lowest.slot, metadata = lowest.metadata, open = false } end
    end

    if not target then return Notify(source, locale("notify_no_phone_to_charge"), "error") end
    if not exports['hype-core']:RemoveItem(source, phoneSettings().powerbankItem, 1, slot) then return end

    fit(source, target, "battery", 100)
    Notify(source, locale("notify_phone_charged"), "success")
end

function UsePhoneItem(source, name, slot, metadata)
    local settings = phoneSettings()
    if name == settings.item then
        UsePhone(source, slot, metadata)
    elseif name == settings.batteryItem then
        useBattery(source, slot, metadata)
    elseif simItemLevel(name) then
        useSim(source, name, simItemLevel(name), slot, metadata)
    elseif name == settings.powerbankItem then
        usePowerbank(source, slot)
    else
        return false
    end
    return true
end

local registered = {}

function RegisterPhoneItems()
    if GetResourceState("ox_inventory") == "started" then return end

    local settings = phoneSettings()
    for _, name in ipairs({ settings.item, settings.batteryItem, simItemOf("fresh"), simItemOf("used"), simItemOf("burned"), settings.powerbankItem }) do
        if type(name) == "string" and not registered[name] then
            registered[name] = true
            exports['hype-core']:RegisterUsableItem(name, function(source, item)
                if not UsePhoneItem(source, name, item and item.slot, item and item.metadata) then
                    Notify(source, locale("notify_item_unusable"), "error")
                end
            end)
        end
    end
end

AddEventHandler("hype-addictions:server:ready", RegisterPhoneItems)

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "dealers" then RegisterPhoneItems() end
end)

lib.callback.register("hype-addictions:server:phone-profile", function(source, data)
    local serial = GetPhoneSerial(source)
    if not serial or type(data) ~= "table" then return Fail(locale("error_invalid_action")) end

    local name = type(data.name) == "string" and TrimString(data.name):sub(1, 24) or ""
    local color = data.color
    local known = false
    for _, value in ipairs(PROFILE_COLORS) do
        if value == color then known = true end
    end
    if not known then color = nil end

    local ok = pcall(MySQL.update.await, "UPDATE hype_addictions_phones SET profile_name = ?, profile_color = ? WHERE serial = ?",
        { name ~= "" and name or nil, color, serial })
    if not ok then return Fail(locale("error_database")) end

    profiles[serial] = { name = name ~= "" and name or nil, color = color }
    return Success({ name = name, color = color })
end)

lib.callback.register("hype-addictions:server:phone-eject", function(source, part)
    local phone = openPhones[source]
    if not phone then return Fail(locale("error_invalid_action")) end
    if not phone.unlocked then return Fail(locale("error_phone_locked")) end
    if closeIfGone(source) then return Fail(locale("error_invalid_action")) end

    local core = exports['hype-core']
    local settings = phoneSettings()

    if part == "sim" then
        if not phone.metadata.sim then return Fail(locale("error_invalid_action")) end
        local uses = math.floor(tonumber(phone.metadata.simUses) or 0)
        local item = simItemOf(simLevel(uses).name)
        if not core:CanCarryItem(source, item, 1) then return Fail(locale("notify_cant_carry")) end

        core:AddItem(source, item, 1, {
            number = phone.metadata.sim,
            uses = uses,
            description = simText(phone.metadata.sim, uses),
        })
        phone.metadata.sim, phone.metadata.simUses = nil, nil
        TriggerEvent("hype-addictions:server:phone-lost", source)
        savePhone(source)
        pushHardware(source)
        return Success()
    end

    if part == "battery" then
        if phone.metadata.battery == nil then return Fail(locale("error_invalid_action")) end
        if not core:CanCarryItem(source, settings.batteryItem, 1) then return Fail(locale("notify_cant_carry")) end

        local charge = math.floor(phone.metadata.battery)
        core:AddItem(source, settings.batteryItem, 1, { charge = charge, description = locale("phone_meta_battery", charge) })
        phone.metadata.battery = nil
        savePhone(source)
        openPhones[source] = nil
        TriggerEvent("hype-addictions:server:phone-lost", source)
        TriggerClientEvent("hype-addictions:client:phone-off", source, "battery_removed")
        return Success()
    end

    return Fail(locale("error_invalid_action"))
end)

RegisterNetEvent("hype-addictions:server:phone-closed", function()
    local source = source
    local phone = openPhones[source]
    if phone and phone.unlocked and phone.metadata.serial then
        grace[phone.metadata.serial] = { key = exports['hype-core']:GetPlayerIdentifier(source), at = os.time() }
    end
    savePhone(source)
    openPhones[source] = nil
end)

lib.callback.register("hype-addictions:server:phone-setup", function(source, data)
    local phone = openPhones[source]
    if not phone or type(data) ~= "table" then return Fail(locale("error_invalid_action")) end

    local serial = phone.metadata.serial
    local setup = setupOf(serial)
    if setup.done then return Fail(locale("error_setup_done")) end

    local name = type(data.name) == "string" and TrimString(data.name) or ""
    if not utf8.len(name) or utf8.len(name) > 24 then return Fail(locale("error_contact_name", 24)) end
    local color = nil
    for _, value in ipairs(PROFILE_COLORS) do
        if value == data.color then color = value end
    end

    local pin = data.pin
    if pin ~= nil and not validPin(pin) then return Fail(locale("error_pin_format")) end

    local ok = pcall(MySQL.update.await, "UPDATE hype_addictions_phones SET profile_name = ?, profile_color = ? WHERE serial = ?",
        { name ~= "" and name or nil, color, serial })
    if not ok then return Fail(locale("error_database")) end
    profiles[serial] = { name = name ~= "" and name or nil, color = color }

    setup.done = true
    setup.pin = pin and pinHash(serial, pin) or nil
    setup.wallpaper = WALLPAPERS[data.wallpaper] and data.wallpaper or "aurora"
    setup.failed, setup.lockedUntil = 0, 0
    saveSetup(serial)

    phone.unlocked = true
    return Success({ profile = { name = name ~= "" and name or false, color = color or false } })
end)

lib.callback.register("hype-addictions:server:phone-unlock", function(source, data)
    local phone = openPhones[source]
    if not phone then return Fail(locale("error_invalid_action")) end
    if phone.unlocked then return Success({ unlocked = true }) end

    local serial = phone.metadata.serial
    local setup = setupOf(serial)
    if not setup.done or not setup.pin then return Fail(locale("error_invalid_action")) end

    local now = os.time()
    if setup.lockedUntil > now then return Success({ unlocked = false, lockSeconds = setup.lockedUntil - now }) end

    local pin = type(data) == "table" and validPin(data.pin)
    if pin and pinHash(serial, pin) == setup.pin then
        setup.failed, setup.lockedUntil = 0, 0
        saveSetup(serial)
        phone.unlocked = true
        return Success({ unlocked = true })
    end

    setup.failed = setup.failed + 1
    local left = PIN_ATTEMPTS - (setup.failed % PIN_ATTEMPTS)
    if setup.failed % PIN_ATTEMPTS == 0 then
        local round = setup.failed // PIN_ATTEMPTS
        setup.lockedUntil = now + math.floor(math.min(3600, LOCKOUT_SECONDS * 2 ^ (round - 1)))
        left = nil
    end
    saveSetup(serial)

    return Success({
        unlocked = false,
        attemptsLeft = left,
        lockSeconds = setup.lockedUntil > now and math.floor(setup.lockedUntil - now) or nil,
    })
end)

lib.callback.register("hype-addictions:server:phone-pin", function(source, data)
    local phone = openPhones[source]
    if not phone or not phone.unlocked or type(data) ~= "table" then return Fail(locale("error_phone_locked")) end

    local serial = phone.metadata.serial
    local setup = setupOf(serial)
    if setup.pin and not (validPin(data.current) and pinHash(serial, data.current) == setup.pin) then
        return Fail(locale("error_pin_wrong"))
    end

    if data.pin == nil then
        setup.pin = nil
    else
        local pin = validPin(data.pin)
        if not pin then return Fail(locale("error_pin_format")) end
        setup.pin = pinHash(serial, pin)
    end
    setup.failed, setup.lockedUntil = 0, 0
    saveSetup(serial)
    return Success({ hasPin = setup.pin ~= nil })
end)

lib.callback.register("hype-addictions:server:phone-wallpaper", function(source, data)
    local phone = openPhones[source]
    if not phone or not phone.unlocked then return Fail(locale("error_phone_locked")) end

    local id = type(data) == "table" and data.id
    if not WALLPAPERS[id] then return Fail(locale("error_invalid_action")) end

    local setup = setupOf(phone.metadata.serial)
    setup.wallpaper = id
    saveSetup(phone.metadata.serial)
    return Success({ wallpaper = id })
end)

local lastReset = {}

lib.callback.register("hype-addictions:server:phone-reset", function(source)
    local phone = openPhones[source]
    if not phone then return Fail(locale("error_invalid_action")) end
    if (lastReset[source] or 0) > GetGameTimer() then return Fail(locale("error_too_fast")) end
    lastReset[source] = GetGameTimer() + 10000

    local slot = heldSlot(source)
    if not slot then
        closeIfGone(source)
        return Fail(locale("error_invalid_action"))
    end

    local serial = newSerial()
    if not serial then return Fail(locale("error_database")) end

    -- Messages and calls belong to the SIM number, so a reset that kept the SIM would hand them to whoever
    -- doesn't know the PIN. The reset wipes the SIM along with the phone
    if phone.metadata.sim then TriggerEvent("hype-addictions:server:phone-lost", source) end
    phone.metadata.sim, phone.metadata.simUses = nil, nil

    grace[phone.metadata.serial] = nil
    phone.metadata.serial = serial
    phone.unlocked = false
    setups[serial] = { done = false, wallpaper = "aurora", failed = 0, lockedUntil = 0 }
    saveSetup(serial)
    exports['hype-core']:SetItemMetadata(source, slot, describe(lib.table.deepclone(phone.metadata)))

    return Success(OpenPhonePayload(source))
end)

CreateThread(function()
    local sinceSave = 0

    while true do
        Wait(DRAIN_TICK_SECONDS * 1000)
        sinceSave = sinceSave + DRAIN_TICK_SECONDS

        local drain = (tonumber(phoneSettings().drainPerMinute) or 0) * DRAIN_TICK_SECONDS / 60

        for source, phone in pairs(openPhones) do
            if drain > 0 and phone.metadata.battery then
                phone.metadata.battery = math.max(0, phone.metadata.battery - drain)

                if phone.metadata.battery <= 0 then
                    savePhone(source)
                    openPhones[source] = nil
                    TriggerEvent("hype-addictions:server:phone-lost", source)
                    TriggerClientEvent("hype-addictions:client:phone-off", source, "battery_dead")
                else
                    pushHardware(source)
                end
            end
        end

        if sinceSave >= 60 then
            sinceSave = 0
            for source in pairs(openPhones) do
                if not savePhone(source) then closeIfGone(source) end
            end
        end
    end
end)

AddEventHandler("playerDropped", function()
    pcall(savePhone, source) -- keeps battery drain and SIM use since the last save
    openPhones[source] = nil
    lastReset[source] = nil
end)

AddEventHandler("hype-core:server:player-unloaded", function(playerId)
    savePhone(playerId)
    openPhones[playerId] = nil
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for source in pairs(openPhones) do savePhone(source) end
end)
