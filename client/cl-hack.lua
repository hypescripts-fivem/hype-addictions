local DUI_URL <const> = ("nui://%s/web/dist/index.html?dui=hackos"):format(GetCurrentResourceName())
local DUI_WIDTH <const>, DUI_HEIGHT <const> = 1920, 1080
local TXD <const>, TXN <const> = "hype_hackos", "screen"
local SCREEN_DISTANCE <const> = 20.0
local TYPING_DICT <const> = "anim@heists@prison_heiststation@cop_reactions"
local TYPING_CLIP <const> = "cop_b_idle"

local DEFAULT_MONITOR <const> = {
    model = "prop_laptop_lester2",
    screenDict = "prop_laptop_lester2",
    screenTexture = "script_rt_tvscreen",
    keyboard = "",
    facesForward = false,
}

local computers = {}
local built = { zones = {} }
local allowed = false
local using = nil
local cam = nil
local dui = nil
local replaced = nil
local textShown = false
local generation = 0

local function settings()
    return GetSettings("general").phoneHack or {}
end

local function monitorSettings()
    local cfg = settings().monitor
    if type(cfg) ~= "table" or not cfg.model or not cfg.screenDict or not cfg.screenTexture then return DEFAULT_MONITOR end
    if cfg.screenDict == DEFAULT_MONITOR.screenDict and cfg.model ~= DEFAULT_MONITOR.model then return DEFAULT_MONITOR end
    return cfg
end

local function ensureDui()
    if dui then return true end

    dui = CreateDui(DUI_URL, DUI_WIDTH, DUI_HEIGHT)
    if not dui then return false end

    local txd = CreateRuntimeTxd(TXD)
    CreateRuntimeTextureFromDuiHandle(txd, TXN, GetDuiHandle(dui))
    return true
end

local function setScreen(on)
    local cfg = monitorSettings()

    if replaced and (not on or replaced.dict ~= cfg.screenDict or replaced.texture ~= cfg.screenTexture) then
        RemoveReplaceTexture(replaced.dict, replaced.texture)
        replaced = nil
    end

    if on and not replaced and ensureDui() then
        AddReplaceTexture(cfg.screenDict, cfg.screenTexture, TXD, TXN)
        replaced = { dict = cfg.screenDict, texture = cfg.screenTexture }
    end
end

local function toScreen(action, data)
    if dui then SendDuiMessage(dui, json.encode({ action = action, data = data })) end
end

local function spawnProps(computer)
    local cfg = monitorSettings()
    if not pcall(lib.requestModel, cfg.model, 5000) then return end

    local heading = (computer.heading + (cfg.facesForward and 180.0 or 0.0)) % 360.0
    local monitor = CreateObject(joaat(cfg.model), computer.coords.x, computer.coords.y, computer.coords.z, false, false, false)
    SetEntityHeading(monitor, heading)
    FreezeEntityPosition(monitor, true)
    SetEntityInvincible(monitor, true)
    SetModelAsNoLongerNeeded(joaat(cfg.model))
    computer.monitor = monitor

    if cfg.keyboard and cfg.keyboard ~= "" and pcall(lib.requestModel, cfg.keyboard, 5000) then
        local forward = vec3(-math.sin(math.rad(computer.heading)), math.cos(math.rad(computer.heading)), 0.0)
        local at = computer.coords - forward * 0.28
        local keyboard = CreateObject(joaat(cfg.keyboard), at.x, at.y, at.z, false, false, false)
        SetEntityHeading(keyboard, computer.heading)
        FreezeEntityPosition(keyboard, true)
        SetModelAsNoLongerNeeded(joaat(cfg.keyboard))
        computer.keyboard = keyboard
    end
end

local function stopUsing()
    if not using then return end
    using = nil

    SetNuiFocus(false, false)
    NuiMessage("hackos:close", {})
    toScreen("hackos:idle", { station = settings().station })

    if cam then
        RenderScriptCams(false, true, 600, true, true)
        DestroyCam(cam, false)
        cam = nil
    end
    StopAnimTask(cache.ped, TYPING_DICT, TYPING_CLIP, 2.0)

    lib.callback.await("hype-addictions:server:hack-finish", false, false)
end

local function cameraOnMonitor(computer)
    local cfg = monitorSettings()
    local min, max = GetModelDimensions(joaat(cfg.model))
    local width, height = max.x - min.x, max.z - min.z

    local target = GetOffsetFromEntityInWorldCoords(computer.monitor, (min.x + max.x) / 2, (min.y + max.y) / 2, min.z + height * 0.6)
    local forward = GetEntityForwardVector(computer.monitor)
    local normal = cfg.facesForward and forward or -forward

    local halfWidthView = math.atan(math.tan(math.rad(25.0)) * 16 / 9)
    local distance = math.max((width / 0.9) / 2 / math.tan(halfWidthView), 0.2)

    local pitch = math.rad(25.0)
    local from = target + normal * (distance * math.cos(pitch)) + vec3(0.0, 0.0, distance * math.sin(pitch))

    cam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", from.x, from.y, from.z, 0.0, 0.0, 0.0, 50.0, false, 0)
    PointCamAtCoord(cam, target.x, target.y, target.z)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 600, true, true)
end

local function useComputer(computer)
    if using or not computer.monitor or IsShopOpen() or IsMeetOpen() or IsAdminOpen() or IsNpcDialogOpen() then return end
    ClosePhone(true)

    local response = lib.callback.await("hype-addictions:server:hack-phones", false)
    if not response or not response.success then
        return Notify(response and response.error or locale("error_generic"), "error")
    end
    if not ensureDui() then return Notify(locale("error_generic"), "error") end
    setScreen(true)

    using = computer
    if textShown then
        exports['hype-core']:HideTextUI()
        textShown = false
    end

    SetEntityHeading(cache.ped, computer.heading)
    if lib.requestAnimDict(TYPING_DICT, 3000) then
        TaskPlayAnim(cache.ped, TYPING_DICT, TYPING_CLIP, 4.0, -4.0, -1, 1, 0.0, false, false, false)
    end

    cameraOnMonitor(computer)

    SetNuiFocus(true, false)
    SetNuiFocusKeepInput(false)
    local data = response.data or {}
    NuiMessage("hackos:open", {
        officer = data.officer or "officer",
        station = data.station or "Police Forensics",
        phones = data.phones or {},
        labels = { hint = locale("hackos_hint"), leave = locale("hackos_leave") },
    })

    CreateThread(function()
        while using == computer do
            if IsEntityDead(cache.ped) or IsPedCuffed(cache.ped) or #(GetEntityCoords(cache.ped) - computer.coords) > 3.0 then
                stopUsing()
                break
            end
            Wait(250)
        end
    end)
end

RegisterNUICallback("hackos:frame", function(frame, cb)
    if using then toScreen("hackos:frame", frame) end
    cb({ success = true })
end)

RegisterNUICallback("hackos:refresh", function(_, cb)
    local response = lib.callback.await("hype-addictions:server:hack-phones", false) or { success = false }
    cb(response.success and { success = true, data = { phones = response.data.phones or {} } } or response)
end)

RegisterNUICallback("hackos:start", function(data, cb)
    if not using then return cb({ success = false, error = locale("error_invalid_action") }) end
    cb(lib.callback.await("hype-addictions:server:hack-start", false, type(data) == "table" and data.slot) or { success = false })
end)

RegisterNUICallback("hackos:launched", function(_, cb)
    lib.callback.await("hype-addictions:server:hack-launched", false)
    cb({ success = true, data = {} })
end)

RegisterNUICallback("hackos:finish", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:hack-finish", false, type(data) == "table" and data.cracked == true) or { success = false })
end)

RegisterNUICallback("hackos:exit", function(_, cb)
    cb({ success = true })
    stopUsing()
end)

RegisterNUICallback("admin:monitor-position", function(_, cb)
    local here = GetEntityCoords(cache.ped)
    local heading = GetEntityHeading(cache.ped)
    local forward = vec3(-math.sin(math.rad(heading)), math.cos(math.rad(heading)), 0.0)
    local spot = here + forward * 0.7

    local ray = StartExpensiveSynchronousShapeTestLosProbe(spot.x, spot.y, spot.z + 0.6, spot.x, spot.y, spot.z - 1.5, 1 + 16, cache.ped, 4)
    local _, hit, point = GetShapeTestResult(ray)
    local z = hit == 1 and point.z or spot.z - 0.2

    cb({ success = true, data = { x = spot.x, y = spot.y, z = z, w = heading } })
end)

local function clearComputers()
    local core = exports['hype-core']
    for _, zone in ipairs(built.zones) do core:RemoveZone(zone) end
    for _, computer in ipairs(computers) do
        if computer.monitor and DoesEntityExist(computer.monitor) then DeleteEntity(computer.monitor) end
        if computer.keyboard and DoesEntityExist(computer.keyboard) then DeleteEntity(computer.keyboard) end
    end
    built = { zones = {} }
    computers = {}
    if textShown then
        core:HideTextUI()
        textShown = false
    end
end

local function buildComputers(gen)
    local cfg = settings()
    if not cfg.enabled then return end

    local core = exports['hype-core']
    local target = UseTarget()
    local distance = tonumber(GetSettings("general").interaction.distance) or 2.0

    for index, location in ipairs(cfg.locations or {}) do
        local computer = {
            coords = vec3(location.x + 0.0, location.y + 0.0, location.z + 0.0),
            heading = (location.w or 0) + 0.0,
        }
        spawnProps(computer)
        if generation ~= gen then
            if computer.monitor then DeleteEntity(computer.monitor) end
            if computer.keyboard then DeleteEntity(computer.keyboard) end
            return
        end
        computers[#computers + 1] = computer

        if target then
            local zone = ("hype-addictions:hack:%d"):format(index)
            core:AddBoxZone(zone, computer.coords, vec3(1.0, 1.0, 1.2), computer.heading, {
                {
                    name = zone,
                    label = locale("target_hack"),
                    icon = "fas fa-laptop-code",
                    distance = distance + 0.5,
                    canInteract = function() return allowed and not using end,
                    onSelect = function() useComputer(computer) end,
                },
            })
            built.zones[#built.zones + 1] = zone
        end
    end
end

local function refresh()
    allowed = lib.callback.await("hype-addictions:server:hack-allowed", false) == true
    generation = generation + 1
    local gen = generation
    stopUsing()
    setScreen(false)
    clearComputers()
    buildComputers(gen)
end

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "general" then refresh() end
end)
AddEventHandler("hype-core:client:player-loaded", refresh)
AddEventHandler("hype-core:client:player-job-updated", function()
    allowed = lib.callback.await("hype-addictions:server:hack-allowed", false) == true
end)
AddEventHandler("hype-core:client:player-unloaded", stopUsing)

CreateThread(function()
    Wait(5000)
    if generation == 0 then refresh() end
end)

CreateThread(function()
    while true do
        local sleep = #computers > 0 and 500 or 2000
        local here = GetEntityCoords(cache.ped)
        local nearest, nearestDistance = nil, nil

        for _, computer in ipairs(computers) do
            local gap = #(here - computer.coords)
            if not nearestDistance or gap < nearestDistance then nearest, nearestDistance = computer, gap end
        end

        local near = nearest ~= nil and nearestDistance <= SCREEN_DISTANCE
        if near ~= (replaced ~= nil) or using then setScreen(near or using ~= nil) end

        local core = exports['hype-core']
        local distance = tonumber(GetSettings("general").interaction.distance) or 2.0
        if near and not UseTarget() and allowed and not using and not IsPhoneOpen() and nearestDistance <= distance + 0.5 then
            sleep = 0
            if not textShown then
                core:ShowTextUI(locale("textui_hack", GetSettings("general").keys.puff.label))
                textShown = true
            end
            if IsControlJustPressed(0, GetSettings("general").keys.puff.control) then
                CreateThread(function() useComputer(nearest) end)
            end
        elseif textShown then
            core:HideTextUI()
            textShown = false
        end

        Wait(sleep)
    end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if cam then RenderScriptCams(false, false, 0, true, true) end
    if using then SetNuiFocus(false, false) end
    setScreen(false)
    clearComputers()
    if dui then DestroyDui(dui) end
end)
