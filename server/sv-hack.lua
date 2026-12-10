local hacks = {}
local cooldowns = {}

local function settings()
    return GetSettings("general").phoneHack or {}
end

local function allowedJob(source)
    local job = exports['hype-core']:GetPlayerJob(source)
    local name = job and job.name
    for _, allowed in ipairs(settings().jobs or {}) do
        if allowed == name then return true end
    end
    return false
end

local function nearComputer(source)
    local maxDistance = tonumber(GetSettings("general").interaction.maxDistance) or 4.0
    for _, location in ipairs(settings().locations or {}) do
        if exports['hype-core']:IsPlayerNearCoords(source, vec3(location.x + 0.0, location.y + 0.0, location.z + 0.0), maxDistance) then
            return true
        end
    end
    return false
end

local function guard(source)
    if not settings().enabled then return Fail(locale("error_hack_disabled")) end
    if not allowedJob(source) then return Fail(locale("error_no_permission")) end
    if not nearComputer(source) then return Fail(locale("error_too_far")) end
end

local function phoneIn(source, slot)
    for _, entry in ipairs(exports['hype-core']:GetItemSlots(source, GetSettings("dealers").phone.item) or {}) do
        if entry.slot == slot then return entry.metadata and entry.metadata.serial or nil end
    end
end

local function putOnCooldown(serial)
    cooldowns[serial] = os.time() + math.floor((tonumber(settings().cooldownMinutes) or 5) * 60)
end

lib.callback.register("hype-addictions:server:hack-allowed", function(source)
    return settings().enabled == true and allowedJob(source)
end)

lib.callback.register("hype-addictions:server:hack-phones", function(source)
    local failure = guard(source)
    if failure then return failure end

    local list = {}
    for _, entry in ipairs(exports['hype-core']:GetItemSlots(source, GetSettings("dealers").phone.item) or {}) do
        local serial = entry.metadata and entry.metadata.serial
        if serial and PhoneHasPin(serial) then
            list[#list + 1] = { slot = entry.slot, serial = serial, cooldown = math.max(0, (cooldowns[serial] or 0) - os.time()) }
        end
    end

    return Success({
        phones = list,
        officer = exports['hype-core']:GetCharacterName(source) or GetPlayerName(source),
        station = settings().station or "Police Forensics",
    })
end)

lib.callback.register("hype-addictions:server:hack-start", function(source, slot)
    local failure = guard(source)
    if failure then return failure end
    if hacks[source] then return Fail(locale("error_hack_busy")) end

    slot = tonumber(slot)
    local serial = slot and phoneIn(source, slot)
    if not serial or not PhoneHasPin(serial) then return Fail(locale("error_hack_no_phone")) end

    local wait = (cooldowns[serial] or 0) - os.time()
    if wait > 0 then return Fail(locale("error_hack_cooldown", math.ceil(wait / 60))) end

    hacks[source] = { serial = serial, slot = slot, started = GetGameTimer(), launched = false }

    local stageSeconds = {}
    for index, seconds in ipairs(settings().stageSeconds or { 9, 8, 7, 6 }) do stageSeconds[index] = tonumber(seconds) or 8 end
    return Success({ lives = tonumber(settings().lives) or 5, stages = #stageSeconds, stageSeconds = stageSeconds, serial = serial })
end)

lib.callback.register("hype-addictions:server:hack-launched", function(source)
    local hack = hacks[source]
    if hack then hack.launched = true end
    return hack ~= nil
end)

lib.callback.register("hype-addictions:server:hack-finish", function(source, cracked)
    local hack = hacks[source]
    hacks[source] = nil
    if not hack then return Fail(locale("error_invalid_action")) end

    if cracked ~= true then
        if hack.launched then putOnCooldown(hack.serial) end
        return Success({ cracked = false, cooldown = math.max(0, (cooldowns[hack.serial] or 0) - os.time()) })
    end

    local failure = guard(source)
    if failure then return failure end

    if not hack.launched or GetGameTimer() - hack.started < (tonumber(settings().minSeconds) or 8) * 1000 then
        putOnCooldown(hack.serial)
        return Fail(locale("error_invalid_action"))
    end
    if phoneIn(source, hack.slot) ~= hack.serial then return Fail(locale("error_hack_no_phone")) end

    local pin = CrackPhonePin(hack.serial)
    if not pin then return Fail(locale("error_hack_no_phone")) end

    Debug("info", "player %s cracked the PIN of phone %s", source, hack.serial)
    Notify(source, locale("notify_hack_pin", hack.serial, pin), "success", 20000)
    return Success({ cracked = true, pin = pin })
end)

AddEventHandler("playerDropped", function()
    local hack = hacks[source]
    if hack and hack.launched then putOnCooldown(hack.serial) end
    hacks[source] = nil
end)
