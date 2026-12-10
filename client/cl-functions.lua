local nuiLoaded = false

local function waitForNui()
    while not nuiLoaded do
        Wait(100)
    end
end

---@return UiConfig
local function buildUiConfig()
    local locales = {}
    for key, value in pairs(lib.getLocales() or {}) do
        if key:sub(1, 6) == "admin_" then locales[key] = value end
    end

    return {
        currency = "$",
        locale = "en-US",
        debug = Config.Debug,
        locales = locales,
    }
end

--- Sends a message to the NUI, waiting until the NUI has reported it is ready.
---@param action string
---@param payload any
---@return nil
function NuiMessage(action, payload)
    waitForNui()
    SendNUIMessage({
        action = action,
        payload = payload
    })
end

--- Whether interactions should use a target resource instead of text UI.
---@return boolean
function ShouldUseTarget()
    return GetSettings("general").interaction.target == true
        and (GetResourceState("ox_target") == "started" or GetResourceState("qb-target") == "started")
end

local function sendUiConfig()
    NuiMessage("setConfig", buildUiConfig())
end

--- Pings the NUI until it answers with nui-ready, then the queued config is sent.
local function fetchNui()
    CreateThread(sendUiConfig)

    while not nuiLoaded do
        if NetworkIsSessionStarted() then
            SendNUIMessage({
                action = "nuiReady",
            })
        end
        Wait(2000)
    end
end

local function onResourceStart(resource)
    if resource ~= GetCurrentResourceName() then return end
    fetchNui()
end

local function onNuiReady(_, cb)
    nuiLoaded = true
    Debug("success", "nui is ready")
    cb("ok")
end

local function onNuiClose(_, cb)
    SetNuiFocus(false, false)
    Debug("info", "nui closed")
    TriggerEvent("hype-addictions:client:ui-closed")
    cb({})
end

AddEventHandler("onResourceStart", onResourceStart)
AddEventHandler("hype-addictions:client:player-loaded", fetchNui)

RegisterNUICallback("nui-ready", onNuiReady)
RegisterNUICallback("close", onNuiClose)
