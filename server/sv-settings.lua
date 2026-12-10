local current = {}
local overridden = {}

function GetSettings(section)
    if not current[section] then
        current[section] = LoadDefaultSettings(section)
    end

    return current[section]
end

function GetDefaultSettings(section)
    return LoadDefaultSettings(section)
end

function IsSettingsOverridden(section)
    return overridden[section] == true
end

local function clientValue(section)
    local value = GetSettings(section)

    if section == "dealers" then
        return { phone = lib.table.deepclone(value.phone), dispatch = value.dispatch }
    end

    if section ~= "general" then return value end

    local copy = lib.table.deepclone(value)
    copy.webhook = nil
    return copy
end

local function broadcast(section)
    TriggerClientEvent("hype-addictions:client:settings", -1, section, clientValue(section))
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

local FILLED <const> = { general = true, substances = true }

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
        if IsSettingsSection(row.key) then
            local decoded, value = pcall(json.decode, row.value)

            if decoded and type(value) == "table" then
                local default = LoadDefaultSettings(row.key)
                if row.key == "general" then value.webhook = nil end
                if FILLED[row.key] then
                    fillMissing(value, default)
                elseif row.key == "dealers" then
                    for key, fallback in pairs(default) do
                        if key ~= "list" and value[key] == nil then value[key] = fallback end
                    end
                    if type(value.phone) == "table" then fillMissing(value.phone, default.phone) end
                elseif row.key == "chat" then
                    for key, fallback in pairs(default) do
                        if value[key] == nil then value[key] = fallback end
                    end
                    if type(value.referral) == "table" then
                        for key, fallback in pairs(default.referral) do
                            if value.referral[key] == nil then value.referral[key] = fallback end
                        end
                    end
                end
                current[row.key] = value
                overridden[row.key] = true
            else
                Debug("error", "saved settings for '%s' are not valid JSON, using the defaults", row.key)
            end
        end
    end

    for _, section in ipairs(SettingsSections) do
        broadcast(section)
    end

    Debug("success", "settings loaded")
end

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
    broadcast(section)
    return true
end

function ResetSettings(section)
    local ok, err = pcall(MySQL.update.await, "DELETE FROM hype_addictions_settings WHERE `key` = ?", { section })

    if not ok then
        Debug("error", "could not reset settings '%s': %s", section, tostring(err))
        return false
    end

    current[section] = LoadDefaultSettings(section)
    overridden[section] = false
    broadcast(section)
    return true
end

lib.callback.register("hype-addictions:server:get-settings", function()
    local all = {}
    for _, section in ipairs(SettingsSections) do
        all[section] = clientValue(section)
    end
    return all
end)
