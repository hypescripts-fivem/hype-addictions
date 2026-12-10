local nuiLoaded = false

local function checkNui()
    while not nuiLoaded do
        Wait(100)
    end
end

function NuiMessage(action, payload)
    checkNui()
    SendNUIMessage({
        action = action,
        payload = payload
    })
end

function UseTarget()
    return GetSettings("general").interaction.target == true
        and (GetResourceState("ox_target") == "started" or GetResourceState("qb-target") == "started")
end

function UiConfig()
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

local function fetchNui()
    CreateThread(function()
        NuiMessage("setConfig", UiConfig())
    end)

    while not nuiLoaded do
        if NetworkIsSessionStarted() then
            SendNUIMessage({
                action = "nuiReady",
            })
        end
        Wait(2000)
    end
end

AddEventHandler("onResourceStart", function(resource)
    if resource == GetCurrentResourceName() then
        fetchNui()
    end
end)

RegisterNetEvent("hype-core:client:player-loaded", function()
    fetchNui()
end)

RegisterNUICallback("nui-ready", function(_, cb)
    nuiLoaded = true
    Debug("success", "nui is ready")
    cb("ok")
end)

RegisterNUICallback("close", function(_, cb)
    SetNuiFocus(false, false)
    Debug("info", "nui closed")
    TriggerEvent("hype-addictions:client:ui-closed")
    cb({})
end)
