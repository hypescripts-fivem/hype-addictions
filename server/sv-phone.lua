local DRAIN_TICK_SECONDS <const> = 15
local SAVE_EVERY_SECONDS <const> = 60
local RESET_COOLDOWN_MS <const> = 10000
local SERIAL_CHARS <const> = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
local PROFILE_COLORS <const> = { "#e8710a", "#1a73e8", "#d93025", "#188038", "#9334e6", "#007b83", "#5f6368" }
local PIN_ATTEMPTS <const> = 5
local LOCKOUT_SECONDS <const> = 60
local GRACE_SECONDS <const> = 120
local DEFAULT_WALLPAPER <const> = "aurora"
local WALLPAPERS <const> = { aurora = true, ember = true, ocean = true, forest = true, mono = true, dusk = true }

local openPhones = {}
local profiles = {}
local setups = {}
local grace = {}
local registered = {}
local lastReset = {}

local function getPhoneSettings()
    return GetSettings("dealers").phone
end

local function createSerial()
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

--- Stores the profile name and colour, false when the database write failed
local function saveProfile(serial, name, color)
    local ok = pcall(MySQL.update.await, "UPDATE hype_addictions_phones SET profile_name = ?, profile_color = ? WHERE serial = ?",
        { name ~= "" and name or nil, color, serial })
    if not ok then return false end

    profiles[serial] = { name = name ~= "" and name or nil, color = color }
    return true
end

local function pickProfileColor(value)
    for i = 1, #PROFILE_COLORS do
        if PROFILE_COLORS[i] == value then return value end
    end
    return nil
end

local function getSetup(serial)
    if setups[serial] then return setups[serial] end

    local ok, row = pcall(MySQL.single.await, "SELECT done, pin, wallpaper, failed, locked_until FROM hype_addictions_phone_setup WHERE serial = ?", { serial })
    local setup
    if ok and row then
        setup = {
            done = ToBoolean(row.done),
            pin = row.pin,
            wallpaper = WALLPAPERS[row.wallpaper] and row.wallpaper or DEFAULT_WALLPAPER,
            failed = tonumber(row.failed) or 0,
            lockedUntil = tonumber(row.locked_until) or 0,
        }
    else
        setup = { done = true, wallpaper = DEFAULT_WALLPAPER, failed = 0, lockedUntil = 0 }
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

--- Starts a fresh phone on the first-run setup screen
local function createSetup(serial)
    setups[serial] = { done = false, wallpaper = DEFAULT_WALLPAPER, failed = 0, lockedUntil = 0 }
    saveSetup(serial)
end

local function hashPin(serial, pin)
    return tostring(GetHashKey(("hype-phone:%s:%s"):format(serial, pin)))
end

local function parsePin(value)
    return type(value) == "string" and value:match("^%d%d%d%d$") or nil
end

--- Counts a wrong PIN and returns the attempts left, or nil when this miss locked the phone (twice as long each round)
local function recordFailedPin(setup, now)
    setup.failed = setup.failed + 1
    if setup.failed % PIN_ATTEMPTS ~= 0 then return PIN_ATTEMPTS - (setup.failed % PIN_ATTEMPTS) end

    local round = setup.failed // PIN_ATTEMPTS
    setup.lockedUntil = now + math.floor(math.min(3600, LOCKOUT_SECONDS * 2 ^ (round - 1)))
    return nil
end

local function buildSetupPayload(setup, unlocked)
    return {
        done = setup.done,
        locked = setup.done and setup.pin ~= nil and not unlocked,
        hasPin = setup.pin ~= nil,
        wallpaper = setup.wallpaper,
        lockSeconds = math.max(0, setup.lockedUntil - os.time()),
    }
end

local function isWithinGrace(source, serial)
    local recent = grace[serial]
    return recent ~= nil and recent.key == Framework.Server.GetPlayerIdentifier(source) and os.time() - recent.at <= GRACE_SECONDS
end

local function isSimTaken(number)
    -- SIMs issued before the registry existed only show up in the SMS history
    local plain = number:gsub("%D", "")
    local ok, used = pcall(MySQL.scalar.await, "SELECT 1 FROM hype_addictions_sms WHERE sender = ? OR receiver = ? LIMIT 1", { plain, plain })
    if ok and used then return true end
    local claimed, rows = pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_sims (number) VALUES (?)", { number })
    return not claimed or (tonumber(rows) or 0) == 0
end

local function createSimNumber()
    for _ = 1, 40 do
        local number = ("555-%04d"):format(math.random(0, 9999))
        if not IsDealerNumber(number) and not isSimTaken(number) then return number end
    end
    return nil
end

local function getSimLevel(uses)
    local settings = getPhoneSettings()
    uses = tonumber(uses) or 0
    if uses >= (tonumber(settings.simBurnedAfter) or 40) then
        return { name = "burned", multiplier = tonumber(settings.simBurnedMultiplier) or 2.5 }
    elseif uses >= (tonumber(settings.simUsedAfter) or 15) then
        return { name = "used", multiplier = tonumber(settings.simUsedMultiplier) or 1.5 }
    end
    return { name = "fresh", multiplier = tonumber(settings.simFreshMultiplier) or 1.0 }
end

local function getSimLevelName(metadata)
    return metadata.sim and getSimLevel(metadata.simUses).name or nil
end

local function getSimItem(level)
    local settings = getPhoneSettings()
    if level == "burned" then return settings.simBurnedItem or "hype_sim_card_burned" end
    if level == "used" then return settings.simUsedItem or "hype_sim_card_used" end
    return settings.simItem
end

local function getSimItemLevel(name)
    for _, level in ipairs({ "fresh", "used", "burned" }) do
        if getSimItem(level) == name then return level end
    end
end

local function buildSimText(number, uses)
    return locale("phone_meta_sim_level", number, locale("sim_level_" .. getSimLevel(uses).name))
end

local function describeMetadata(metadata)
    local parts = {}
    if metadata.serial then parts[#parts + 1] = locale("phone_meta_serial", metadata.serial) end
    parts[#parts + 1] = metadata.battery and locale("phone_meta_battery", math.floor(metadata.battery)) or locale("phone_meta_no_battery")
    parts[#parts + 1] = metadata.sim and buildSimText(metadata.sim, metadata.simUses) or locale("phone_meta_no_sim")
    metadata.description = table.concat(parts, " | ")
    return metadata
end

--- Finds the open phone in the inventory by its serial (it may have moved slots). nil when it was given away or dropped
local function findHeldSlot(source, serial)
    local phone = openPhones[source]
    if not phone then return nil end
    serial = serial or phone.metadata.serial

    for _, entry in ipairs(Modules.Server.Inventory.GetItemSlots(source, getPhoneSettings().item)) do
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

    local slot = findHeldSlot(source)
    if not slot then return false end
    Modules.Server.Inventory.SetItemMetadata(source, slot, describeMetadata(lib.table.deepclone(phone.metadata)))
    return true
end

local function turnOffPhone(source, reason)
    openPhones[source] = nil
    DropPlayerCall(source)
    TriggerClientEvent("hype-addictions:client:phone-off", source, reason)
end

--- Closes the phone when it is no longer in the inventory, so its SIM and battery can't be taken out twice
local function closeIfGone(source)
    if findHeldSlot(source) then return false end
    turnOffPhone(source, "phone_gone")
    return true
end

local function pushHardware(source)
    local phone = openPhones[source]
    if not phone then return end
    TriggerClientEvent("hype-addictions:client:phone-hardware", source, {
        battery = phone.metadata.battery,
        sim = phone.metadata.sim,
        simLevel = getSimLevelName(phone.metadata),
    })
end

local function buildOpenPhonePayload(source)
    local phone = openPhones[source]
    if not phone then return nil end

    local metadata = phone.metadata
    local profile = loadProfile(metadata.serial)
    return {
        battery = metadata.battery,
        sim = metadata.sim,
        simLevel = getSimLevelName(metadata),
        serial = metadata.serial,
        profile = { name = profile.name or false, color = profile.color or false },
        setup = buildSetupPayload(getSetup(metadata.serial), phone.unlocked == true),
    }
end

local function usePhone(source, slot, metadata)
    metadata = lib.table.deepclone(type(metadata) == "table" and metadata or {})

    if openPhones[source] then return end
    if metadata.battery == nil then return Notify(source, locale("notify_phone_no_battery"), "error") end
    if (tonumber(metadata.battery) or 0) <= 0 then return Notify(source, locale("notify_phone_battery_dead"), "error") end

    if not metadata.serial then
        metadata.serial = createSerial()
        if not metadata.serial then return Notify(source, locale("error_database"), "error") end
        Modules.Server.Inventory.SetItemMetadata(source, slot, describeMetadata(lib.table.deepclone(metadata)))
        createSetup(metadata.serial)
    end

    local setup = getSetup(metadata.serial)
    local unlocked = setup.done and setup.pin == nil
    if setup.done and not unlocked and isWithinGrace(source, metadata.serial) then
        unlocked = true
    end

    openPhones[source] = { slot = slot, metadata = metadata, unlocked = unlocked }
    TriggerClientEvent("hype-addictions:client:phone-open", source, buildOpenPhonePayload(source))
end

local function findPhoneWithout(source, field)
    local open = openPhones[source]
    if open and open.metadata[field] == nil then
        return { slot = open.slot, metadata = open.metadata, open = true }
    end

    for _, entry in ipairs(Modules.Server.Inventory.GetItemSlots(source, getPhoneSettings().item)) do
        local metadata = entry.metadata or {}
        if metadata[field] == nil and not (open and open.slot == entry.slot) and (entry.count or 1) == 1 then
            return { slot = entry.slot, metadata = lib.table.deepclone(metadata), open = false }
        end
    end
end

local function findPhoneToCharge(source)
    local open = openPhones[source]
    if open and open.metadata.battery ~= nil and open.metadata.battery < 100 then
        return { slot = open.slot, metadata = open.metadata, open = true }
    end

    local lowest
    for _, entry in ipairs(Modules.Server.Inventory.GetItemSlots(source, getPhoneSettings().item)) do
        local battery = entry.metadata and tonumber(entry.metadata.battery)
        if battery and battery < 100 and (not lowest or battery < lowest.battery) and not (open and open.slot == entry.slot) then
            lowest = { slot = entry.slot, metadata = lib.table.deepclone(entry.metadata), battery = battery }
        end
    end
    if lowest then return { slot = lowest.slot, metadata = lowest.metadata, open = false } end
end

local function fitPart(source, target, field, value, extra)
    local metadata = target.open and openPhones[source].metadata or target.metadata
    metadata[field] = value
    for key, extraValue in pairs(extra or {}) do metadata[key] = extraValue end

    if target.open then
        savePhone(source)
        pushHardware(source)
    else
        Modules.Server.Inventory.SetItemMetadata(source, target.slot, describeMetadata(target.metadata))
    end
end

local function useBattery(source, slot, metadata)
    local target = findPhoneWithout(source, "battery")
    if not target then return Notify(source, locale("notify_no_phone_for_battery"), "error") end

    local charge = tonumber(metadata and metadata.charge) or 100
    if not Modules.Server.Inventory.RemoveItem(source, getPhoneSettings().batteryItem, 1, slot) then return end

    fitPart(source, target, "battery", math.max(0, math.min(100, charge)))
    Notify(source, locale("notify_phone_battery_installed", math.floor(charge)), "success")
end

local function useSim(source, name, level, slot, metadata)
    local target = findPhoneWithout(source, "sim")
    if not target then return Notify(source, locale("notify_no_phone_for_sim"), "error") end

    local number = type(metadata) == "table" and type(metadata.number) == "string" and metadata.number or createSimNumber()
    if not number then return Notify(source, locale("error_database"), "error") end
    -- SIMs handed out before the registry existed: claim their number now so it is never issued again
    pcall(MySQL.update.await, "INSERT IGNORE INTO hype_addictions_sims (number) VALUES (?)", { number })
    local settings = getPhoneSettings()
    local baseline = level == "burned" and (tonumber(settings.simBurnedAfter) or 40)
        or level == "used" and (tonumber(settings.simUsedAfter) or 15)
        or 0
    local uses = type(metadata) == "table" and tonumber(metadata.uses) and math.max(0, math.floor(tonumber(metadata.uses))) or baseline
    if not Modules.Server.Inventory.RemoveItem(source, name, 1, slot) then return end

    fitPart(source, target, "sim", number, { simUses = uses })
    Notify(source, locale("notify_phone_sim_installed", number) .. " (" .. locale("sim_level_" .. getSimLevel(uses).name) .. ")", "success")
end

local function usePowerbank(source, slot)
    local target = findPhoneToCharge(source)
    if not target then return Notify(source, locale("notify_no_phone_to_charge"), "error") end
    if not Modules.Server.Inventory.RemoveItem(source, getPhoneSettings().powerbankItem, 1, slot) then return end

    fitPart(source, target, "battery", 100)
    Notify(source, locale("notify_phone_charged"), "success")
end

local function registerPhoneItems()
    if Modules.Server.Inventory.Name == "ox_inventory" then return end

    local settings = getPhoneSettings()
    for _, name in ipairs({ settings.item, settings.batteryItem, getSimItem("fresh"), getSimItem("used"), getSimItem("burned"), settings.powerbankItem }) do
        if type(name) == "string" and not registered[name] then
            registered[name] = true
            Framework.Server.RegisterUsableItem(name, function(source, item)
                if not UsePhoneItem(source, name, item and item.slot, item and item.metadata) then
                    Notify(source, locale("notify_item_unusable"), "error")
                end
            end)
        end
    end
end

local function ejectSim(source, phone)
    if not phone.metadata.sim then return Fail(locale("error_invalid_action")) end
    local uses = math.floor(tonumber(phone.metadata.simUses) or 0)
    local item = getSimItem(getSimLevel(uses).name)
    if not Modules.Server.Inventory.CanCarryItem(source, item, 1) then return Fail(locale("notify_cant_carry")) end

    Modules.Server.Inventory.AddItem(source, item, 1, {
        number = phone.metadata.sim,
        uses = uses,
        description = buildSimText(phone.metadata.sim, uses),
    })
    phone.metadata.sim, phone.metadata.simUses = nil, nil
    DropPlayerCall(source)
    savePhone(source)
    pushHardware(source)
    return Success()
end

local function ejectBattery(source, phone)
    if phone.metadata.battery == nil then return Fail(locale("error_invalid_action")) end
    local batteryItem = getPhoneSettings().batteryItem
    if not Modules.Server.Inventory.CanCarryItem(source, batteryItem, 1) then return Fail(locale("notify_cant_carry")) end

    local charge = math.floor(phone.metadata.battery)
    Modules.Server.Inventory.AddItem(source, batteryItem, 1, { charge = charge, description = locale("phone_meta_battery", charge) })
    phone.metadata.battery = nil
    savePhone(source)
    turnOffPhone(source, "battery_removed")
    return Success()
end

local function ejectPart(source, part)
    local phone = openPhones[source]
    if not phone then return Fail(locale("error_invalid_action")) end
    if not phone.unlocked then return Fail(locale("error_phone_locked")) end
    if closeIfGone(source) then return Fail(locale("error_invalid_action")) end

    if part == "sim" then return ejectSim(source, phone) end
    if part == "battery" then return ejectBattery(source, phone) end
    return Fail(locale("error_invalid_action"))
end

local function updateProfile(source, data)
    local serial = GetPhoneSerial(source)
    if not serial or type(data) ~= "table" then return Fail(locale("error_invalid_action")) end

    local name = type(data.name) == "string" and TrimString(data.name):sub(1, 24) or ""
    local color = pickProfileColor(data.color)
    if not saveProfile(serial, name, color) then return Fail(locale("error_database")) end

    return Success({ name = name, color = color })
end

local function finishSetup(source, data)
    local phone = openPhones[source]
    if not phone or type(data) ~= "table" then return Fail(locale("error_invalid_action")) end

    local serial = phone.metadata.serial
    local setup = getSetup(serial)
    if setup.done then return Fail(locale("error_setup_done")) end

    local name = type(data.name) == "string" and TrimString(data.name) or ""
    if not utf8.len(name) or utf8.len(name) > 24 then return Fail(locale("error_contact_name", 24)) end
    local color = pickProfileColor(data.color)

    local pin = data.pin
    if pin ~= nil and not parsePin(pin) then return Fail(locale("error_pin_format")) end

    if not saveProfile(serial, name, color) then return Fail(locale("error_database")) end

    setup.done = true
    setup.pin = pin and hashPin(serial, pin) or nil
    setup.wallpaper = WALLPAPERS[data.wallpaper] and data.wallpaper or DEFAULT_WALLPAPER
    setup.failed, setup.lockedUntil = 0, 0
    saveSetup(serial)

    phone.unlocked = true
    return Success({ profile = { name = name ~= "" and name or false, color = color or false } })
end

local function unlockPhone(source, data)
    local phone = openPhones[source]
    if not phone then return Fail(locale("error_invalid_action")) end
    if phone.unlocked then return Success({ unlocked = true }) end

    local serial = phone.metadata.serial
    local setup = getSetup(serial)
    if not setup.done or not setup.pin then return Fail(locale("error_invalid_action")) end

    local now = os.time()
    if setup.lockedUntil > now then return Success({ unlocked = false, lockSeconds = setup.lockedUntil - now }) end

    local pin = type(data) == "table" and parsePin(data.pin)
    if pin and hashPin(serial, pin) == setup.pin then
        setup.failed, setup.lockedUntil = 0, 0
        saveSetup(serial)
        phone.unlocked = true
        return Success({ unlocked = true })
    end

    local left = recordFailedPin(setup, now)
    saveSetup(serial)

    return Success({
        unlocked = false,
        attemptsLeft = left,
        lockSeconds = setup.lockedUntil > now and math.floor(setup.lockedUntil - now) or nil,
    })
end

local function changePin(source, data)
    local phone = openPhones[source]
    if not phone or not phone.unlocked or type(data) ~= "table" then return Fail(locale("error_phone_locked")) end

    local serial = phone.metadata.serial
    local setup = getSetup(serial)
    if setup.pin and not (parsePin(data.current) and hashPin(serial, data.current) == setup.pin) then
        return Fail(locale("error_pin_wrong"))
    end

    if data.pin == nil then
        setup.pin = nil
    else
        local pin = parsePin(data.pin)
        if not pin then return Fail(locale("error_pin_format")) end
        setup.pin = hashPin(serial, pin)
    end
    setup.failed, setup.lockedUntil = 0, 0
    saveSetup(serial)
    return Success({ hasPin = setup.pin ~= nil })
end

local function changeWallpaper(source, data)
    local phone = openPhones[source]
    if not phone or not phone.unlocked then return Fail(locale("error_phone_locked")) end

    local id = type(data) == "table" and data.id
    if not WALLPAPERS[id] then return Fail(locale("error_invalid_action")) end

    local setup = getSetup(phone.metadata.serial)
    setup.wallpaper = id
    saveSetup(phone.metadata.serial)
    return Success({ wallpaper = id })
end

local function resetPhone(source)
    local phone = openPhones[source]
    if not phone then return Fail(locale("error_invalid_action")) end
    if (lastReset[source] or 0) > GetGameTimer() then return Fail(locale("error_too_fast")) end
    lastReset[source] = GetGameTimer() + RESET_COOLDOWN_MS

    local slot = findHeldSlot(source)
    if not slot then
        closeIfGone(source)
        return Fail(locale("error_invalid_action"))
    end

    local serial = createSerial()
    if not serial then return Fail(locale("error_database")) end

    -- Messages and calls belong to the SIM number, so a reset that kept the SIM would hand them to whoever
    -- doesn't know the PIN. The reset wipes the SIM along with the phone
    if phone.metadata.sim then DropPlayerCall(source) end
    phone.metadata.sim, phone.metadata.simUses = nil, nil

    grace[phone.metadata.serial] = nil
    phone.metadata.serial = serial
    phone.unlocked = false
    createSetup(serial)
    Modules.Server.Inventory.SetItemMetadata(source, slot, describeMetadata(lib.table.deepclone(phone.metadata)))

    return Success(buildOpenPhonePayload(source))
end

local function drainBatteries(drain)
    for source, phone in pairs(openPhones) do
        if drain > 0 and phone.metadata.battery then
            phone.metadata.battery = math.max(0, phone.metadata.battery - drain)

            if phone.metadata.battery <= 0 then
                savePhone(source)
                turnOffPhone(source, "battery_dead")
            else
                pushHardware(source)
            end
        end
    end
end

local function runDrainLoop()
    local sinceSave = 0

    while true do
        Wait(DRAIN_TICK_SECONDS * 1000)
        sinceSave = sinceSave + DRAIN_TICK_SECONDS

        drainBatteries((tonumber(getPhoneSettings().drainPerMinute) or 0) * DRAIN_TICK_SECONDS / 60)

        if sinceSave >= SAVE_EVERY_SECONDS then
            sinceSave = 0
            for source in pairs(openPhones) do
                if not savePhone(source) then closeIfGone(source) end
            end
        end
    end
end

---@return integer count phones open right now
function CountOpenPhones()
    local count = 0
    for _ in pairs(openPhones) do count = count + 1 end
    return count
end

---@param serial string
---@return boolean
function HasPhonePin(serial)
    local setup = getSetup(serial)
    return setup.done and setup.pin ~= nil
end

--- Brute-forces the stored PIN hash
---@param serial string
---@return string? pin
function CrackPhonePin(serial)
    local setup = getSetup(serial)
    if not setup.pin then return nil end
    for value = 0, 9999 do
        local pin = ("%04d"):format(value)
        if hashPin(serial, pin) == setup.pin then return pin end
    end
end

---@param source number
---@return boolean
function IsPhoneUnlocked(source)
    local phone = openPhones[source]
    return phone ~= nil and phone.unlocked == true
end

--- Serial of the open phone, nil while it is closed or on the lock screen
---@param source number
---@return string?
function GetPhoneSerial(source)
    local phone = openPhones[source]
    return phone and phone.unlocked and phone.metadata.serial or nil
end

---@param source number
---@return table profile name and color, empty while no unlocked phone is open
function GetPhoneProfile(source)
    local serial = GetPhoneSerial(source)
    return serial and loadProfile(serial) or {}
end

---@param source number
---@return string? number
function GetPhoneSim(source)
    local phone = openPhones[source]
    return phone and phone.metadata.sim or nil
end

---@return table<number, string> serials unlocked phones by player source
function GetOpenPhoneSources()
    local list = {}
    for source, phone in pairs(openPhones) do
        if phone.metadata.serial and phone.unlocked then list[source] = phone.metadata.serial end
    end
    return list
end

---@param source number
---@return boolean
function IsPhoneOpen(source)
    return openPhones[source] ~= nil
end

--- Counts a use of the SIM and rolls whether this message tips off the police
---@param source number
---@param percent number base risk, scaled by how burned the SIM is
---@return boolean
function RollPhoneTipOff(source, percent)
    local multiplier = 1.0
    local phone = openPhones[source]

    if phone and phone.metadata.sim then
        local before = getSimLevel(phone.metadata.simUses)
        multiplier = before.multiplier
        phone.metadata.simUses = (tonumber(phone.metadata.simUses) or 0) + 1

        local after = getSimLevel(phone.metadata.simUses)
        if after.name ~= before.name then
            Notify(source, locale("notify_sim_level_" .. after.name), "inform")
            pushHardware(source)
        end
    end

    if not GetSettings("dealers").dispatch or IsVpnOn(source) then return false end

    local chance = math.min(100, math.max(0, (tonumber(percent) or 0) * multiplier))
    return math.random() * 100 < chance
end

---@param source number
---@param name string item name
---@param slot number?
---@param metadata table?
---@return boolean handled false when the item is not a phone item
function UsePhoneItem(source, name, slot, metadata)
    local settings = getPhoneSettings()
    local simLevel = getSimItemLevel(name)
    if name == settings.item then
        usePhone(source, slot, metadata)
    elseif name == settings.batteryItem then
        useBattery(source, slot, metadata)
    elseif simLevel then
        useSim(source, name, simLevel, slot, metadata)
    elseif name == settings.powerbankItem then
        usePowerbank(source, slot)
    else
        return false
    end
    return true
end

local function createSimsTable()
    pcall(MySQL.query.await, "CREATE TABLE IF NOT EXISTS `hype_addictions_sims` (`number` VARCHAR(16) NOT NULL PRIMARY KEY, " ..
        "`created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)")
end

local function onSettingsChanged(section)
    if section == "dealers" then registerPhoneItems() end
end

local function onPhoneClosed()
    if GetInvokingResource() then return end
    local source = source
    local phone = openPhones[source]
    if phone and phone.unlocked and phone.metadata.serial then
        grace[phone.metadata.serial] = { key = Framework.Server.GetPlayerIdentifier(source), at = os.time() }
    end
    savePhone(source)
    openPhones[source] = nil
end

local function onPlayerDropped()
    pcall(savePhone, source) -- keeps battery drain and SIM use since the last save
    openPhones[source] = nil
    lastReset[source] = nil
end

local function onPlayerUnloaded(playerId)
    savePhone(playerId)
    openPhones[playerId] = nil
end

local function onResourceStop(resource)
    if resource ~= GetCurrentResourceName() then return end
    for source in pairs(openPhones) do savePhone(source) end
end

AddEventHandler("hype-addictions:server:ready", createSimsTable)
AddEventHandler("hype-addictions:server:ready", registerPhoneItems)
AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)
AddEventHandler("hype-addictions:server:player-unloaded", onPlayerUnloaded)
AddEventHandler("playerDropped", onPlayerDropped)
AddEventHandler("onResourceStop", onResourceStop)
RegisterNetEvent("hype-addictions:server:phone-closed", onPhoneClosed)

lib.callback.register("hype-addictions:server:phone-profile", updateProfile)
lib.callback.register("hype-addictions:server:phone-eject", ejectPart)
lib.callback.register("hype-addictions:server:phone-setup", finishSetup)
lib.callback.register("hype-addictions:server:phone-unlock", unlockPhone)
lib.callback.register("hype-addictions:server:phone-pin", changePin)
lib.callback.register("hype-addictions:server:phone-wallpaper", changeWallpaper)
lib.callback.register("hype-addictions:server:phone-reset", resetPhone)

CreateThread(runDrainLoop)
