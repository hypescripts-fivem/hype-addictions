local MENU_COMMAND <const> = Config.Commands.Menu

local showAllUntil = 0
local lastSent

--- Sends the addiction bars to the HUD: every bar while the menu command is active, otherwise only the
--- ones in withdrawal. Skips the NUI message when nothing changed.
local function refreshHud()
    local substances = GetSettings("substances")
    local showAll = GetGameTimer() < showAllUntil
    local bars = {}

    for _, addiction in ipairs(Addictions) do
        local cfg = substances[addiction.id]
        local low = cfg and addiction.level < cfg.withdrawalBelow

        if showAll or low then
            bars[#bars + 1] = { id = addiction.id, label = addiction.label, level = addiction.level, low = low or false }
        end
    end

    local encoded = json.encode(bars)
    if encoded == lastSent then return end
    lastSent = encoded

    NuiMessage("hud:set", { bars = bars })
end

local function onSettingsChanged(section)
    if section == "substances" then refreshHud() end
end

local function onMenuCommand()
    if #Addictions == 0 then
        return Notify(locale("notify_no_addictions"), "inform")
    end

    local seconds = tonumber(GetSettings("general").hudCommandSeconds) or 5
    showAllUntil = GetGameTimer() + seconds * 1000
    refreshHud()

    SetTimeout(seconds * 1000 + 50, refreshHud)
end

AddEventHandler("hype-addictions:state-changed", refreshHud)
AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)

RegisterCommand(MENU_COMMAND.name, onMenuCommand, false)

if MENU_COMMAND.key then
    RegisterKeyMapping(MENU_COMMAND.name, MENU_COMMAND.help, "keyboard", MENU_COMMAND.key)
end

TriggerEvent("chat:addSuggestion", "/" .. MENU_COMMAND.name, MENU_COMMAND.help)
