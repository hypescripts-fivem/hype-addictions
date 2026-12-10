local DEFAULT_STAGE_SECONDS <const> = { 9, 8, 7, 6 }

local hacks = {}
local cooldowns = {}

local function getHackSettings()
    return GetSettings("general").phoneHack or {}
end

local function hasAllowedJob(source)
    local job = Framework.Server.GetPlayerJob(source)
    local name = job and job.name
    for _, allowed in ipairs(getHackSettings().jobs or {}) do
        if allowed == name then return true end
    end
    return false
end

local function isNearComputer(source)
    local maxDistance = tonumber(GetSettings("general").interaction.maxDistance) or 4.0
    for _, location in ipairs(getHackSettings().locations or {}) do
        if IsPlayerNearCoords(source, vec3(location.x + 0.0, location.y + 0.0, location.z + 0.0), maxDistance) then
            return true
        end
    end
    return false
end

--- Returns a Fail response when the player may not use the forensics computer right now, nil otherwise
local function getAccessFailure(source)
    if not getHackSettings().enabled then return Fail(locale("error_hack_disabled")) end
    if not hasAllowedJob(source) then return Fail(locale("error_no_permission")) end
    if not isNearComputer(source) then return Fail(locale("error_too_far")) end
end

local function getPhoneSlots(source)
    return Modules.Server.Inventory.GetItemSlots(source, GetSettings("dealers").phone.item) or {}
end

local function getPhoneSerialInSlot(source, slot)
    for _, entry in ipairs(getPhoneSlots(source)) do
        if entry.slot == slot then return entry.metadata and entry.metadata.serial or nil end
    end
end

local function getCooldownLeft(serial)
    return math.max(0, (cooldowns[serial] or 0) - os.time())
end

local function putOnCooldown(serial)
    cooldowns[serial] = os.time() + math.floor((tonumber(getHackSettings().cooldownMinutes) or 5) * 60)
end

local function isHackAllowed(source)
    return getHackSettings().enabled == true and hasAllowedJob(source)
end

local function getHackablePhones(source)
    local failure = getAccessFailure(source)
    if failure then return failure end

    local list = {}
    for _, entry in ipairs(getPhoneSlots(source)) do
        local serial = entry.metadata and entry.metadata.serial
        if serial and HasPhonePin(serial) then
            list[#list + 1] = { slot = entry.slot, serial = serial, cooldown = getCooldownLeft(serial) }
        end
    end

    return Success({
        phones = list,
        officer = Framework.Server.GetCharacterName(source) or GetPlayerName(source),
        station = getHackSettings().station or "Police Forensics",
    })
end

local function startHack(source, slot)
    local failure = getAccessFailure(source)
    if failure then return failure end
    if hacks[source] then return Fail(locale("error_hack_busy")) end

    slot = tonumber(slot)
    local serial = slot and getPhoneSerialInSlot(source, slot)
    if not serial or not HasPhonePin(serial) then return Fail(locale("error_hack_no_phone")) end

    local wait = getCooldownLeft(serial)
    if wait > 0 then return Fail(locale("error_hack_cooldown", math.ceil(wait / 60))) end

    hacks[source] = { serial = serial, slot = slot, started = GetGameTimer(), launched = false }

    local settings = getHackSettings()
    local stageSeconds = {}
    for index, seconds in ipairs(settings.stageSeconds or DEFAULT_STAGE_SECONDS) do stageSeconds[index] = tonumber(seconds) or 8 end
    return Success({ lives = tonumber(settings.lives) or 5, stages = #stageSeconds, stageSeconds = stageSeconds, serial = serial })
end

local function markHackLaunched(source)
    local hack = hacks[source]
    if hack then hack.launched = true end
    return hack ~= nil
end

local function finishHack(source, cracked)
    local hack = hacks[source]
    hacks[source] = nil
    if not hack then return Fail(locale("error_invalid_action")) end

    if cracked ~= true then
        if hack.launched then putOnCooldown(hack.serial) end
        return Success({ cracked = false, cooldown = getCooldownLeft(hack.serial) })
    end

    local failure = getAccessFailure(source)
    if failure then return failure end

    if not hack.launched or GetGameTimer() - hack.started < (tonumber(getHackSettings().minSeconds) or 8) * 1000 then
        putOnCooldown(hack.serial)
        return Fail(locale("error_invalid_action"))
    end
    if getPhoneSerialInSlot(source, hack.slot) ~= hack.serial then return Fail(locale("error_hack_no_phone")) end

    local pin = CrackPhonePin(hack.serial)
    if not pin then return Fail(locale("error_hack_no_phone")) end

    Debug("info", "player %s cracked the PIN of phone %s", source, hack.serial)
    Notify(source, locale("notify_hack_pin", hack.serial, pin), "success", 20000)
    return Success({ cracked = true, pin = pin })
end

local function onPlayerDropped()
    local hack = hacks[source]
    if hack and hack.launched then putOnCooldown(hack.serial) end
    hacks[source] = nil
end

lib.callback.register("hype-addictions:server:hack-allowed", isHackAllowed)
lib.callback.register("hype-addictions:server:hack-phones", getHackablePhones)
lib.callback.register("hype-addictions:server:hack-start", startHack)
lib.callback.register("hype-addictions:server:hack-launched", markHackLaunched)
lib.callback.register("hype-addictions:server:hack-finish", finishHack)

AddEventHandler("playerDropped", onPlayerDropped)
