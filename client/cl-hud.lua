local showAllUntil = 0
local lastSent = nil

function RefreshHud()
    local substances = GetSettings("substances")
    local showAll = GetGameTimer() < showAllUntil
    local bars = {}

    for _, addiction in ipairs(Addictions) do
        local cfg = substances[addiction.id]
        local low = cfg and addiction.level < cfg.withdrawalBelow

        if showAll or low then
            bars[#bars + 1] = { id = addiction.id, label = addiction.label, level = addiction.level }
        end
    end

    local encoded = json.encode(bars)
    if encoded == lastSent then return end
    lastSent = encoded

    NuiMessage("hud:set", { bars = bars })
end

AddEventHandler("hype-addictions:state-changed", RefreshHud)

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "substances" then RefreshHud() end
end)

RegisterCommand(Config.Commands.Menu.name, function()
    if #Addictions == 0 then
        return Notify(locale("notify_no_addictions"), "inform")
    end

    local seconds = tonumber(GetSettings("general").hudCommandSeconds) or 5
    showAllUntil = GetGameTimer() + seconds * 1000
    RefreshHud()

    SetTimeout(seconds * 1000 + 50, RefreshHud)
end, false)

if Config.Commands.Menu.key then
    RegisterKeyMapping(Config.Commands.Menu.name, Config.Commands.Menu.help, "keyboard", Config.Commands.Menu.key)
end

TriggerEvent("chat:addSuggestion", "/" .. Config.Commands.Menu.name, Config.Commands.Menu.help)
