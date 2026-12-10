local PHONE_MODEL <const> = "prop_npc_phone_02"
local ANIM_DICT <const> = "cellphone@"
local ANIM_CLIP <const> = "cellphone_text_read_base"
local CALL_CLIP <const> = "cellphone_call_listen_base"

local TOWERS <const> = {
    vec2(-300.0, -900.0),
    vec2(1300.0, -1700.0),
    vec2(-1500.0, -500.0),
    vec2(1850.0, 3700.0),
    vec2(1700.0, 4800.0),
    vec2(-200.0, 6300.0),
}

local phoneOpen = false
local phoneOpening = false
local phoneProp = nil

function IsPhoneOpen()
    return phoneOpen
end

function GetSignalBars()
    local ped = cache.ped
    if IsPedSwimmingUnderWater(ped) then return 0 end

    local coords = GetEntityCoords(ped)
    local nearest = math.huge
    for _, tower in ipairs(TOWERS) do
        nearest = math.min(nearest, #(coords.xy - tower))
    end

    local bars = nearest < 1200.0 and 4 or nearest < 2200.0 and 3 or nearest < 3200.0 and 2 or 1

    if GetInteriorFromEntity(ped) ~= 0 then bars = bars - 1 end
    if coords.z < -5.0 then bars = math.min(bars, 1) end

    return math.max(0, math.min(4, bars))
end

local ROUTE_MAX_POINTS <const> = 160

local function sampleRoute(force)
    if not force and not GetDealForPhone() and not IsWaypointActive() then return {} end

    local slot = 1
    local ok = GetPosAlongGpsTypeRoute(true, 0.0, slot)
    if not ok then
        slot = 0
        ok = GetPosAlongGpsTypeRoute(true, 0.0, slot)
        if not ok then return {} end
    end

    local length = GetGpsBlipRouteLength()
    if not length or length <= 0 then return {}, slot, length end

    local step = math.max(15.0, length / ROUTE_MAX_POINTS)
    local points = {}
    local distance = 0.0

    while distance <= length do
        local found, pos = GetPosAlongGpsTypeRoute(true, distance, slot)
        if not found or not pos then break end
        points[#points + 1] = { x = math.floor(pos.x * 10) / 10, y = math.floor(pos.y * 10) / 10, z = pos.z }
        distance = distance + step
    end

    return points, slot, length
end

if Config.Debug then
    RegisterCommand("addictions_route", function()
        local points, slot, length = sampleRoute(true)
        print(("[hype-addictions] route slot %s, length %s m, %d points"):format(tostring(slot), tostring(length), #points))
        if #points < 2 then return print("[hype-addictions] no GPS route found: set a waypoint first") end

        local untilTime = GetGameTimer() + 30000
        CreateThread(function()
            while GetGameTimer() < untilTime do
                for index = 2, #points do
                    local a, b = points[index - 1], points[index]
                    DrawLine(a.x, a.y, a.z + 1.0, b.x, b.y, b.z + 1.0, 66, 133, 244, 255)
                end
                Wait(0)
            end
        end)
    end, false)
end

local animToken = 0

function SetPhoneAnim(kind)
    animToken = animToken + 1
    local token = animToken

    if not lib.requestAnimDict(ANIM_DICT, 5000) then return end
    if token ~= animToken then return end

    local clip = kind == "call" and CALL_CLIP or ANIM_CLIP
    local other = kind == "call" and ANIM_CLIP or CALL_CLIP
    if IsEntityPlayingAnim(cache.ped, ANIM_DICT, other, 3) then
        StopAnimTask(cache.ped, ANIM_DICT, other, 8.0)
        ClearPedSecondaryTask(cache.ped)
    end
    TaskPlayAnim(cache.ped, ANIM_DICT, clip, 3.0, 3.0, -1, 49, 0.0, false, false, false)
end

local function holdPhone()
    SetPhoneAnim(IsInPhoneCall() and "call" or "text")

    local ok = pcall(lib.requestModel, PHONE_MODEL, 5000)
    if not ok then return end

    local coords = GetEntityCoords(cache.ped)
    phoneProp = CreateObject(joaat(PHONE_MODEL), coords.x, coords.y, coords.z + 0.2, true, true, false)
    AttachEntityToEntity(phoneProp, cache.ped, GetPedBoneIndex(cache.ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(joaat(PHONE_MODEL))
end

local function dropPhone()
    animToken = animToken + 1
    StopAnimTask(cache.ped, ANIM_DICT, ANIM_CLIP, 1.0)
    StopAnimTask(cache.ped, ANIM_DICT, CALL_CLIP, 1.0)
    RemoveAnimDict(ANIM_DICT)

    if phoneProp and DoesEntityExist(phoneProp) then
        DetachEntity(phoneProp, true, false)
        DeleteEntity(phoneProp)
    end
    phoneProp = nil
end

local function swallowPause()
    CreateThread(function()
        local minUntil, maxUntil = GetGameTimer() + 500, GetGameTimer() + 3000

        while GetGameTimer() < maxUntil and (GetGameTimer() < minUntil or IsDisabledControlPressed(0, 200) or IsDisabledControlPressed(0, 199)) do
            DisableControlAction(0, 199, true)
            DisableControlAction(0, 200, true)
            DisableControlAction(0, 322, true)
            Wait(0)
        end
    end)
end

function ClosePhone(tellUi)
    if not phoneOpen then return end
    phoneOpen = false
    swallowPause()

    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    dropPhone()
    TriggerServerEvent("hype-addictions:server:phone-closed")

    if tellUi then NuiMessage("phone:close", {}) end
end

local function openPhone(hardware)
    if phoneOpen or phoneOpening then return end

    local function refuse()
        TriggerServerEvent("hype-addictions:server:phone-closed")
    end

    if IsBlackedOut() or IsPedCuffed(cache.ped) then return refuse() end
    if IsEntityDead(cache.ped) or exports['hype-core']:GetIsPlayerDead() then return refuse() end
    if IsShopOpen() or IsAdminOpen() or IsMeetOpen() or IsNpcDialogOpen() then return refuse() end

    phoneOpening = true
    local contacts = lib.callback.await("hype-addictions:server:phone-contacts", false)
    phoneOpening = false
    if IsShopOpen() or IsAdminOpen() or IsMeetOpen() or IsNpcDialogOpen() then return refuse() end
    phoneOpen = true

    local vpnState = lib.callback.await("hype-addictions:server:phone-vpn-state", false)
    hardware = type(hardware) == "table" and hardware or {}
    NuiMessage("phone:open", {
        brand = GetSettings("dealers").phone.brand,
        contacts = contacts or {},
        signal = GetSignalBars(),
        vpn = type(vpnState) == "table" and vpnState or false,
        battery = hardware.battery,
        sim = hardware.sim or false,
        simLevel = hardware.simLevel or false,
        serial = hardware.serial or false,
        profile = hardware.profile or false,
        setup = hardware.setup or false,
    })
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    holdPhone()
    NuiMessage("phone:call-sync", GetCurrentCall() or false)

    CreateThread(function()
        local nextCheck = 0
        local nextSignal = 0
        local nextGps = 0
        local nextRoute = 0
        local lastSignal = nil
        local routeShown = true
        local sentAt, sentDeal = nil, true

        while phoneOpen do
            DisableControlAction(0, 1, true)
            DisableControlAction(0, 2, true)
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 140, true)
            DisableControlAction(0, 141, true)
            DisableControlAction(0, 142, true)
            DisableControlAction(0, 257, true)
            DisableControlAction(0, 263, true)
            DisableControlAction(0, 199, true)
            DisableControlAction(0, 200, true)
            DisableControlAction(0, 322, true)
            DisablePlayerFiring(cache.playerId, true)

            if GetGameTimer() >= nextRoute then
                nextRoute = GetGameTimer() + 3000
                local points = sampleRoute()
                if #points > 0 or routeShown then
                    routeShown = #points > 0
                    NuiMessage("phone:route-line", { points = points })
                end
            end

            if GetGameTimer() >= nextGps then
                nextGps = GetGameTimer() + 1000
                local here = GetEntityCoords(cache.ped)
                local deal = GetDealForPhone()
                if deal or sentDeal or not sentAt or #(here - sentAt) > 2.0 then
                    sentAt, sentDeal = here, deal ~= nil
                    NuiMessage("phone:gps", { deal = deal or false, player = { x = here.x, y = here.y } })
                end
            end

            if GetGameTimer() >= nextSignal then
                nextSignal = GetGameTimer() + 2000
                local bars = GetSignalBars()
                if bars ~= lastSignal then
                    lastSignal = bars
                    NuiMessage("phone:signal", { bars = bars })
                end
            end

            if GetGameTimer() >= nextCheck then
                nextCheck = GetGameTimer() + 250
                if IsEntityDead(cache.ped) or IsPedCuffed(cache.ped) or IsBlackedOut() then
                    ClosePhone(true)
                    break
                end
            end

            Wait(0)
        end
    end)
end

RegisterNetEvent("hype-addictions:client:phone-open", openPhone)

RegisterNetEvent("hype-addictions:client:phone-hardware", function(hardware)
    NuiMessage("phone:hardware", {
        battery = hardware and hardware.battery,
        sim = hardware and hardware.sim or false,
        simLevel = hardware and hardware.simLevel or false,
    })
end)

RegisterNetEvent("hype-addictions:client:phone-off", function(reason)
    if not phoneOpen then return end
    phoneOpen = false
    swallowPause()
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    dropPhone()
    NuiMessage("phone:close", {})
    if reason == "battery_dead" then
        Notify(locale("notify_phone_battery_dead"), "error")
    elseif reason == "battery_removed" then
        Notify(locale("notify_phone_battery_removed"), "error")
    end -- "phone_gone": the phone left the inventory, nothing to explain
end)

RegisterNUICallback("phone:profile", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:phone-profile", false, data) or { success = false })
end)

RegisterNUICallback("phone:eject", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:phone-eject", false, data and data.part) or { success = false })
end)

RegisterNetEvent("hype-addictions:client:phone-dealer-status", function(data)
    if IsPhoneOpen() then NuiMessage("phone:dealer-status", data) end
end)

RegisterNetEvent("hype-addictions:client:phone-message", function(message)
    NuiMessage("phone:message", message)
    if not phoneOpen then
        Notify(locale("notify_phone_message", message.name or message.dealer), "inform")
    end
end)

RegisterNUICallback("phone:get-thread", function(data, cb)
    local response = lib.callback.await("hype-addictions:server:phone-thread", false, data and data.dealer)
    cb({ success = true, data = response })
end)

RegisterNUICallback("phone:mark-read", function(data, cb)
    cb({ success = lib.callback.await("hype-addictions:server:phone-mark-read", false, data and data.dealer) == true })
end)

RegisterNUICallback("phone:send", function(data, cb)
    if type(data) ~= "table" then return cb({ success = false }) end

    if GetSignalBars() == 0 then return cb({ success = false, error = "no_service" }) end

    local dealer = data.dealer
    data.dealer = nil
    cb(lib.callback.await("hype-addictions:server:phone-send", false, dealer, data) or { success = false })
end)

local function phoneUnlocked()
    local contacts = lib.callback.await("hype-addictions:server:phone-contacts", false)
    local vpnState = lib.callback.await("hype-addictions:server:phone-vpn-state", false)
    if not phoneOpen then return end
    NuiMessage("phone:contacts", { contacts = contacts or {} })
    if type(vpnState) == "table" then NuiMessage("phone:vpn", vpnState) end
end

RegisterNUICallback("phone:setup", function(data, cb)
    local payload = type(data) == "table" and {
        name = data.name, color = data.color, pin = data.pin, wallpaper = data.wallpaper,
    } or nil
    local response = lib.callback.await("hype-addictions:server:phone-setup", false, payload) or { success = false }
    cb(response)
    if response.success then phoneUnlocked() end
end)

RegisterNUICallback("phone:unlock", function(data, cb)
    local response = lib.callback.await("hype-addictions:server:phone-unlock", false, type(data) == "table" and { pin = data.pin } or nil)
        or { success = false }
    cb(response)
    if response.success and response.data and response.data.unlocked then phoneUnlocked() end
end)

RegisterNUICallback("phone:pin", function(data, cb)
    local payload = type(data) == "table" and { current = data.current, pin = data.pin } or nil
    cb(lib.callback.await("hype-addictions:server:phone-pin", false, payload) or { success = false })
end)

RegisterNUICallback("phone:wallpaper", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:phone-wallpaper", false, type(data) == "table" and { id = data.id } or nil)
        or { success = false })
end)

RegisterNUICallback("phone:reset", function(_, cb)
    local response = lib.callback.await("hype-addictions:server:phone-reset", false) or { success = false }
    cb({ success = response.success, error = response.error })
    if not response.success or type(response.data) ~= "table" or not phoneOpen then return end

    local hardware = response.data
    NuiMessage("phone:open", {
        brand = GetSettings("dealers").phone.brand,
        contacts = {},
        signal = GetSignalBars(),
        vpn = false,
        battery = hardware.battery,
        sim = hardware.sim or false,
        simLevel = hardware.simLevel or false,
        serial = hardware.serial or false,
        profile = hardware.profile or false,
        setup = hardware.setup or false,
    })
end)

RegisterNUICallback("phone:contact-save", function(data, cb)
    local payload = type(data) == "table" and { name = data.name, number = data.number } or nil
    cb(lib.callback.await("hype-addictions:server:phone-contact-save", false, payload) or { success = false })
end)

RegisterNUICallback("phone:contact-delete", function(data, cb)
    local payload = type(data) == "table" and { number = data.number } or nil
    cb(lib.callback.await("hype-addictions:server:phone-contact-delete", false, payload) or { success = false })
end)

RegisterNUICallback("phone:resolve", function(data, cb)
    local payload = type(data) == "table" and { number = data.number } or nil
    local response = lib.callback.await("hype-addictions:server:phone-resolve", false, payload) or { success = false }
    cb(response)

    if response.success and response.data and response.data.kind == "dealer" then
        local contacts = lib.callback.await("hype-addictions:server:phone-contacts", false)
        if IsPhoneOpen() then NuiMessage("phone:contacts", { contacts = contacts or {} }) end
    end
end)

RegisterNUICallback("phone:typing", function(data, cb)
    if phoneOpen then SetNuiFocusKeepInput(not (data and data.typing)) end
    cb({ success = true })
end)

RegisterNUICallback("phone:vpn", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:phone-vpn", false, data and data.on == true) or { success = false })
end)

RegisterNUICallback("phone:call", function(data, cb)
    if GetSignalBars() == 0 then return cb({ success = false, error = locale("error_no_service") }) end
    local target = type(data) == "table" and { dealer = data.dealer, number = data.number } or nil
    local response = lib.callback.await("hype-addictions:server:phone-call", false, target) or { success = false }
    if response.success and response.data and response.data.call then SetOutgoingCall(response.data.call, response.data.number or "") end
    cb(response)
end)

RegisterNUICallback("phone:recents", function(_, cb)
    cb(lib.callback.await("hype-addictions:server:phone-recents", false) or { success = false })
end)

RegisterNUICallback("phone:rate", function(data, cb)
    cb(lib.callback.await("hype-addictions:server:phone-rate", false, data and data.dealer, data and data.stars) or { success = false })
end)

RegisterNUICallback("phone:vpn-buy", function(_, cb)
    cb(lib.callback.await("hype-addictions:server:phone-vpn-buy", false) or { success = false })
end)

RegisterNetEvent("hype-addictions:client:phone-vpn", function(state)
    if IsPhoneOpen() then NuiMessage("phone:vpn", state) end
end)

RegisterNUICallback("phone:wallet", function(_, cb)
    cb({ success = true, data = lib.callback.await("hype-addictions:server:phone-wallet", false) or {} })
end)

RegisterNUICallback("phone:route", function(_, cb)
    cb({ success = RouteToDeal() })
end)

RegisterNUICallback("phone:close", function(_, cb)
    ClosePhone(false)
    cb({ success = true })
end)

AddEventHandler("hype-core:client:player-unloaded", function()
    ClosePhone(true)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if phoneOpen then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
        dropPhone()
    end
end)
