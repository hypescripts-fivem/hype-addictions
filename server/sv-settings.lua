-- Sections whose saved value is deep-filled with any keys missing from the defaults
local FILLED_SECTIONS <const> = { general = true, substances = true }

local current = {}
local overridden = {}

--- Returns the live settings of a section, loading the defaults on first use.
---@param section string
---@return table
function GetSettings(section)
    if not current[section] then
        current[section] = LoadDefaultSettings(section)
    end

    return current[section]
end

--- Returns a fresh copy of a section's config defaults.
---@param section string
---@return table
function GetDefaultSettings(section)
    return LoadDefaultSettings(section)
end

--- Whether the section has saved settings in the database.
---@param section string
---@return boolean
function IsSettingsOverridden(section)
    return overridden[section] == true
end

--- The part of a section the clients may see.
local function getClientValue(section)
    local value = GetSettings(section)

    if section == "dealers" then
        return { phone = lib.table.deepclone(value.phone), dispatch = value.dispatch }
    end

    if section ~= "general" then return value end

    local copy = lib.table.deepclone(value)
    copy.webhook = nil
    return copy
end

local function broadcastSection(section)
    TriggerClientEvent("hype-addictions:client:settings", -1, section, getClientValue(section))
    TriggerEvent("hype-addictions:settings-changed", section)
end

local function fillMissing(value, default)
    for key, fallback in pairs(default) do
        if value[key] == nil then
            value[key] = type(fallback) == "table" and lib.table.deepclone(fallback) or fallback
        elseif type(value[key]) == "table" and type(fallback) == "table" and fallback[1] == nil and next(fallback) ~= nil then
            fillMissing(value[key], fallback)
        end
    end
    return value
end

--- Fills only the top-level keys missing from `value`, optionally skipping one key.
local function fillMissingTopLevel(value, default, skipKey)
    for key, fallback in pairs(default) do
        if key ~= skipKey and value[key] == nil then value[key] = fallback end
    end
end

local function fillSavedValue(section, value)
    local default = LoadDefaultSettings(section)
    if section == "general" then value.webhook = nil end

    if FILLED_SECTIONS[section] then
        fillMissing(value, default)
    elseif section == "dealers" then
        fillMissingTopLevel(value, default, "list")
        if type(value.phone) == "table" then fillMissing(value.phone, default.phone) end
    elseif section == "chat" then
        fillMissingTopLevel(value, default)
        if type(value.referral) == "table" then fillMissingTopLevel(value.referral, default.referral) end
    end
end

local function applySavedRow(row)
    if not IsSettingsSection(row.key) then return end

    local decoded, value = pcall(json.decode, row.value)
    if not decoded or type(value) ~= "table" then
        Debug("error", "saved settings for '%s' are not valid JSON, using the defaults", row.key)
        return
    end

    fillSavedValue(row.key, value)
    current[row.key] = value
    overridden[row.key] = true
end

--- Loads every section from the defaults and the database, then sends them to all clients.
function LoadSettings()
    for _, section in ipairs(SettingsSections) do
        current[section] = LoadDefaultSettings(section)
        overridden[section] = false
    end

    local ok, rows = pcall(MySQL.query.await, "SELECT `key`, `value` FROM hype_addictions_settings")
    if not ok then
        Debug("error", "could not read hype_addictions_settings: %s", tostring(rows))
        rows = {}
    end

    for _, row in ipairs(rows or {}) do
        applySavedRow(row)
    end

    for _, section in ipairs(SettingsSections) do
        broadcastSection(section)
    end

    Debug("success", "settings loaded")
end

--- Saves a section to the database and broadcasts it.
---@param section string
---@param value table
---@return boolean saved
function SetSettings(section, value)
    local ok, err = pcall(MySQL.update.await,
        "INSERT INTO hype_addictions_settings (`key`, `value`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `value` = VALUES(`value`)",
        { section, json.encode(value) })

    if not ok then
        Debug("error", "could not save settings '%s': %s", section, tostring(err))
        return false
    end

    current[section] = value
    overridden[section] = true
    broadcastSection(section)
    return true
end

--- Deletes a section's saved settings, falls back to the defaults and broadcasts them.
---@param section string
---@return boolean reset
function ResetSettings(section)
    local ok, err = pcall(MySQL.update.await, "DELETE FROM hype_addictions_settings WHERE `key` = ?", { section })

    if not ok then
        Debug("error", "could not reset settings '%s': %s", section, tostring(err))
        return false
    end

    current[section] = LoadDefaultSettings(section)
    overridden[section] = false
    broadcastSection(section)
    return true
end

local function getAllClientSettings()
    local all = {}
    for _, section in ipairs(SettingsSections) do
        all[section] = getClientValue(section)
    end
    return all
end

lib.callback.register("hype-addictions:server:get-settings", getAllClientSettings)
