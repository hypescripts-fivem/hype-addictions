local Addiction <const> = require "shared.logic.addiction"
local Logs <const> = require "config.server.logs"

local MAX_CRISIS_ROWS <const> = 50
local MAX_PLAYER_ROWS <const> = 100

local ACTIONS <const> = {
    set_level = true,
    set_addicted = true,
    clear_addiction = true,
    reset_puffs = true,
    reset_treatment = true,
}

local function openAdminPanel(source)
    if not source or source == 0 then return end
    if not Framework.Server.IsAdmin(source) then return end

    TriggerClientEvent("hype-addictions:client:open-admin", source)
end

local function logAdmin(source, message)
    if not Logs.adminActions then return end
    local webhook = Logs.webhook
    if type(webhook) ~= "string" or webhook == "" then return end

    local embed = {
        {
            color = 16777215,
            title = locale("log_title_admin"),
            description = ("%s\n%s"):format(FormatPlayerForLog(source), message),
            footer = { text = os.date("%d.%m.%Y - %H:%M:%S") },
        },
    }

    PerformHttpRequest(webhook, function() end, "POST", json.encode({ username = "Hype Addictions", embeds = embed }),
        { ["Content-Type"] = "application/json" })
end

--- Registers an admin-only callback; errors in the handler are logged and answered with a generic failure
local function adminCallback(name, handler)
    lib.callback.register("hype-addictions:server:" .. name, function(source, data)
        if not source or not Framework.Server.IsAdmin(source) then
            return Fail(locale("error_no_permission"))
        end

        local ok, response = pcall(handler, source, data)
        if not ok then
            Debug("error", "admin callback %s failed: %s", name, tostring(response))
            return Fail(locale("error_generic"))
        end

        return response
    end)
end

local function getOnlineSource(identifier)
    for source, state in pairs(GetOnlineStates()) do
        if state.identifier == identifier then return source end
    end
end

local function buildRecordView(substance, record)
    return {
        substance = substance,
        addicted = record.addicted,
        level = record.level,
        puffs = record.puffs,
        treatment = record.treatment,
    }
end

local function countRows(query)
    local ok, value = pcall(MySQL.scalar.await, query)
    return ok and tonumber(value) or 0
end

local function countKeys(set)
    local count = 0
    for _ in pairs(set) do count = count + 1 end
    return count
end

local function getAddictedTotals()
    local totals = {}
    for _, row in ipairs(MySQL.query.await("SELECT substance, COUNT(*) AS count FROM hype_addictions WHERE addicted = 1 GROUP BY substance") or {}) do
        totals[row.substance] = tonumber(row.count) or 0
    end
    return totals
end

--- Online stats of one substance; marks the players it counts in `seen` and adds those in withdrawal to `crisis`
local function buildSubstanceStats(id, cfg, states, total, seen, crisis)
    local online, withdrawal, treatment, overdose, levelSum = 0, 0, 0, 0, 0

    for source, state in pairs(states) do
        local record = state.records[id]
        if record and record.addicted then
            online = online + 1
            levelSum = levelSum + (tonumber(record.level) or 0)
            seen.addicted[source] = true

            local tier = Addiction.withdrawalTier(record, cfg)
            if tier > 0 then
                withdrawal = withdrawal + 1
                seen.withdrawal[source] = true
                crisis[#crisis + 1] = {
                    source = source,
                    identifier = state.identifier,
                    name = state.name,
                    substance = id,
                    label = locale(cfg.label),
                    level = math.floor((tonumber(record.level) or 0) * 10 + 0.5) / 10,
                    tier = tier,
                }
            end
            if record.treatment then
                treatment = treatment + 1
                seen.treatment[source] = true
            end
            if Addiction.isOverdosed(record, cfg) then overdose = overdose + 1 end
        end
    end

    return {
        id = id,
        label = locale(cfg.label),
        addictedTotal = math.max(total or 0, online),
        addictedOnline = online,
        withdrawalOnline = withdrawal,
        treatmentOnline = treatment,
        overdoseOnline = overdose,
        averageLevel = online > 0 and math.floor(levelSum / online + 0.5) or 0,
    }
end

local function getOverview()
    local substances = GetSettings("substances")
    local states = GetOnlineStates()
    local totals = getAddictedTotals()

    local seen = { addicted = {}, withdrawal = {}, treatment = {} }
    local crisis = {}

    local list = {}
    for id, cfg in pairs(substances) do
        list[#list + 1] = buildSubstanceStats(id, cfg, states, totals[id], seen, crisis)
    end

    -- Worst withdrawal first, then the lowest bar
    table.sort(crisis, function(a, b)
        if a.tier ~= b.tier then return a.tier > b.tier end
        return a.level < b.level
    end)
    while #crisis > MAX_CRISIS_ROWS do table.remove(crisis) end

    local onlinePlayers = countKeys(states)
    local activeDeals = countKeys(Deals or {})

    table.sort(list, function(a, b) return a.id < b.id end)
    return Success({
        substances = list,
        summary = {
            addictedPlayers = countRows("SELECT COUNT(DISTINCT identifier) FROM hype_addictions WHERE addicted = 1"),
            onlinePlayers = onlinePlayers,
            addictedOnline = countKeys(seen.addicted),
            withdrawalOnline = countKeys(seen.withdrawal),
            treatmentOnline = countKeys(seen.treatment),
        },
        crisis = crisis,
        economy = {
            activeDeals = activeDeals,
            openPhones = CountOpenPhones and CountOpenPhones() or 0,
            phones = countRows("SELECT COUNT(*) FROM hype_addictions_phones"),
            vpnActive = countRows("SELECT COUNT(*) FROM hype_addictions_vpn WHERE expires_at > NOW()"),
            chatAccounts = countRows("SELECT COUNT(*) FROM hype_addictions_chat_accounts"),
            listings = countRows("SELECT COUNT(*) FROM hype_addictions_chat_listings WHERE expires_at > NOW()"),
            callsToday = countRows("SELECT COUNT(*) FROM hype_addictions_phone_calls WHERE created_at >= CURDATE()"),
        },
    })
end

local function searchPlayers(_, data)
    local search = type(data) == "table" and type(data.search) == "string" and TrimString(data.search):sub(1, 64) or ""
    local like = "%" .. search:gsub("[%%_]", "\\%0") .. "%"

    local rows = MySQL.query.await(
        "SELECT identifier, name, substance, puffs, addicted, level, treatment FROM hype_addictions WHERE identifier LIKE ? OR name LIKE ? ORDER BY updated_at DESC LIMIT 500",
        { like, like }) or {}

    local players = {}
    local order = {}

    local function getPlayerEntry(identifier, name)
        if not players[identifier] then
            players[identifier] = { identifier = identifier, name = name or identifier, online = false, records = {} }
            order[#order + 1] = identifier
        end
        return players[identifier]
    end

    -- Online players first: their live records win over the database rows
    local lower = search:lower()
    for source, state in pairs(GetOnlineStates()) do
        if search == "" or state.identifier:lower():find(lower, 1, true) or state.name:lower():find(lower, 1, true) then
            local entry = getPlayerEntry(state.identifier, state.name)
            entry.online = true
            entry.source = source

            for substance, record in pairs(state.records) do
                entry.records[substance] = buildRecordView(substance, record)
            end
        end
    end

    for _, row in ipairs(rows) do
        local entry = getPlayerEntry(row.identifier, row.name)
        if not entry.online and not entry.records[row.substance] then
            entry.records[row.substance] = buildRecordView(row.substance, RecordFromRow(row))
        end
    end

    local list = {}
    for _, identifier in ipairs(order) do
        local entry = players[identifier]
        local records = {}
        for _, record in pairs(entry.records) do records[#records + 1] = record end
        table.sort(records, function(a, b) return a.substance < b.substance end)
        entry.records = records

        list[#list + 1] = entry
        if #list >= MAX_PLAYER_ROWS then break end
    end

    return Success({ players = list })
end

local function applyAction(record, cfg, action, value)
    if action == "set_level" then
        record.level = value
        -- The bar only exists for addicted players, so a level above 0 makes them addicted
        if value > 0 then record.addicted = true end
    elseif action == "set_addicted" then
        record.addicted = true
        record.puffs = 0
        if record.level <= 0 then record.level = cfg.startLevel end
    elseif action == "clear_addiction" then
        record.addicted = false
        record.level = 0
        record.puffs = 0
        record.excess = 0
        record.treatment = nil
    elseif action == "reset_puffs" then
        record.puffs = 0
    elseif action == "reset_treatment" then
        record.treatment = nil
    end

    return record
end

--- Applies an action to an offline character's record in the database; returns false when the character is unknown
local function applyOfflineAction(identifier, substance, cfg, action, value)
    local row = MySQL.single.await("SELECT puffs, addicted, level, excess, treatment FROM hype_addictions WHERE identifier = ? AND substance = ?",
        { identifier, substance })
    -- No row for this substance yet: allowed when the character exists in the table at all
    if not row and not MySQL.scalar.await("SELECT 1 FROM hype_addictions WHERE identifier = ? LIMIT 1", { identifier }) then
        return false
    end

    local record = applyAction(row and RecordFromRow(row) or Addiction.new(), cfg, action, value)
    MySQL.insert.await("INSERT INTO hype_addictions (identifier, substance, puffs, addicted, level, excess, treatment) VALUES (?, ?, ?, ?, ?, ?, ?) " ..
        "ON DUPLICATE KEY UPDATE puffs = VALUES(puffs), addicted = VALUES(addicted), level = VALUES(level), excess = VALUES(excess), treatment = VALUES(treatment)", {
        identifier, substance, record.puffs, record.addicted and 1 or 0, record.level, record.excess or 0,
        record.treatment and json.encode(record.treatment) or nil,
    })
    return true
end

local function runPlayerAction(source, data)
    if type(data) ~= "table" or type(data.identifier) ~= "string" or not ACTIONS[data.action] then
        return Fail(locale("error_invalid_action"))
    end

    local cfg = GetSettings("substances")[data.substance]
    if not cfg then return Fail(locale("error_invalid_action")) end

    local value
    if data.action == "set_level" then
        value = tonumber(data.value)
        if not value or value < 0 or value > 100 then return Fail(locale("error_invalid_action")) end
    end

    local target = getOnlineSource(data.identifier)

    if target then
        local record = applyAction(GetRecord(target, data.substance), cfg, data.action, value)
        UpdateRecord(target, data.substance, record)
        SaveState(target)
    elseif not applyOfflineAction(data.identifier, data.substance, cfg, data.action, value) then
        return Fail(locale("error_player_not_found"))
    end

    logAdmin(source, locale("log_player_action", data.action, data.substance, data.identifier, value or "-"))
    return Success()
end

local function listChat()
    return Success(GetChatModeration())
end

local function deleteChatEntry(source, data)
    if type(data) ~= "table" or (data.kind ~= "room" and data.kind ~= "listing") or not tonumber(data.id) then
        return Fail(locale("error_invalid_action"))
    end

    local id = math.floor(tonumber(data.id))
    local deleted, name = DeleteChatEntry(data.kind, id)
    if not deleted then return Fail(locale("error_invalid_action")) end

    logAdmin(source, locale("log_chat_deleted", data.kind, id, name or "-"))
    return Success()
end

local function getAllSettings()
    local settings, defaults, overridden = {}, {}, {}

    for _, section in ipairs(SettingsSections) do
        settings[section] = GetSettings(section)
        defaults[section] = GetDefaultSettings(section)
        overridden[section] = IsSettingsOverridden(section)
    end

    local presets = lib.table.deepclone(require "config.effect_presets")

    return Success({ settings = settings, defaults = defaults, overridden = overridden, presets = presets })
end

local function saveSettings(source, data)
    if type(data) ~= "table" or not IsSettingsSection(data.section) then return Fail(locale("error_invalid_settings", "section")) end

    local clean, field = ValidateSettings(data.section, data.value)
    if not clean then return Fail(locale("error_invalid_settings", field or data.section)) end

    if not SetSettings(data.section, clean) then return Fail(locale("error_database")) end

    logAdmin(source, locale("log_settings_saved", data.section))
    return Success()
end

local function resetSettings(source, data)
    if type(data) ~= "table" or not IsSettingsSection(data.section) then return Fail(locale("error_invalid_settings", "section")) end

    if not ResetSettings(data.section) then return Fail(locale("error_database")) end

    logAdmin(source, locale("log_settings_reset", data.section))
    return Success()
end

lib.addCommand(Config.Commands.Admin.name, {
    help = Config.Commands.Admin.help,
    params = {},
    restricted = "group.admin",
}, openAdminPanel)

adminCallback("admin-overview", getOverview)
adminCallback("admin-players", searchPlayers)
adminCallback("admin-player-action", runPlayerAction)
adminCallback("admin-chat-list", listChat)
adminCallback("admin-chat-delete", deleteChatEntry)
adminCallback("admin-settings", getAllSettings)
adminCallback("admin-save-settings", saveSettings)
adminCallback("admin-reset-settings", resetSettings)
