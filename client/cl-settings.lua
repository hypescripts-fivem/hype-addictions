local current = {}

function GetSettings(section)
    if not current[section] then
        current[section] = LoadDefaultSettings(section)
    end

    return current[section]
end

local function apply(section, value)
    if not IsSettingsSection(section) or type(value) ~= "table" then return end

    current[section] = value
    TriggerEvent("hype-addictions:settings-changed", section)
end

CreateThread(function()
    local all = lib.callback.await("hype-addictions:server:get-settings", false)

    for section, value in pairs(all or {}) do
        apply(section, value)
    end
end)

RegisterNetEvent("hype-addictions:client:settings", function(section, value)
    apply(section, value)
    Debug("info", "settings '%s' updated", section)
end)
