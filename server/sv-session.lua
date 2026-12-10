local Addiction <const> = require "shared.logic.addiction"
local Purity <const> = require "shared.logic.purity"

local sessions = {}
local busyUntil = {}
local registeredItems = {}

Blackouts = {}

local function isOnline(source)
    return GetPlayerName(source) ~= nil
end

local function endSession(source, reason)
    if not sessions[source] then return end
    sessions[source] = nil
    if reason then TriggerClientEvent("hype-addictions:client:session-ended", source, reason) end
end

local function startBlackout(source, substance, record, cfg)
    Addiction.afterBlackout(record, cfg)
    -- A token per blackout, so an earlier blackout's timer can't end a later one early
    local token = {}
    Blackouts[source] = token
    endSession(source, "blackout")
    TriggerClientEvent("hype-addictions:client:blackout", source, cfg.blackoutSeconds, substance)

    SetTimeout(cfg.blackoutSeconds * 1000, function()
        if Blackouts[source] == token then Blackouts[source] = nil end
    end)
end

--- Applies one use of a substance; returns whether it caused a blackout
local function applyUse(source, substance, gain)
    local cfg = GetSettings("substances")[substance]
    if not cfg or not isOnline(source) then return false end

    RecordUse(source, substance, gain)

    local record, events = Addiction.applyUse(GetRecord(source, substance), cfg, gain)

    if events.becameAddicted then Notify(source, locale("notify_addicted", locale(cfg.label)), "warning") end
    if events.treatmentReset then Notify(source, locale("notify_treatment_reset"), "error") end

    local blackout = Addiction.shouldBlackout(record, cfg)
    if blackout then startBlackout(source, substance, record, cfg) end

    UpdateRecord(source, substance, record)
    return blackout
end

--- Item metadata describing a purity.
---@param purity number
---@return { purity: number, description: string }
function PurityMetadata(purity)
    return { purity = purity, description = locale("purity_meta", locale("purity_" .. Purity.tier(purity)), purity) }
end

local function notifyPurity(source, purity)
    if purity then Notify(source, locale("purity_meta", locale("purity_" .. Purity.tier(purity)), purity), "inform") end
end

local function rollSideEffect(source, purity)
    if math.random() >= Purity.sideEffectChance(purity) then return end
    TriggerClientEvent("hype-addictions:client:side-effect", source, math.random() < 0.7 and "cough" or "nausea")
end

local function getFirstStack(source, item)
    local entry = Modules.Server.Inventory.GetItemSlots(source, item)[1]
    if not entry then return nil end
    return entry.slot, Purity.read(entry.metadata and entry.metadata.purity)
end

--- Plays a single use animation and blocks new uses until it is over
local function playOnce(source, item, product)
    busyUntil[source] = GetGameTimer() + (tonumber(product.useMs) or 5000)
    TriggerClientEvent("hype-addictions:client:play-once", source, item, product)
end

--- Whether the player may start using an item now; tells them why not where that helps
local function canStartUsing(source)
    if sessions[source] or (busyUntil[source] or 0) > GetGameTimer() then
        Notify(source, locale("notify_already_using"), "error")
        return false
    end
    if Blackouts[source] then return false end

    local options = GetSettings("general").session
    if not options.allowInVehicle and GetVehiclePedIsIn(GetPlayerPed(source), false) ~= 0 then
        Notify(source, locale("notify_cant_use_now"), "error")
        return false
    end
    if not lib.callback.await("hype-addictions:client:can-start", source) then
        Notify(source, locale("notify_cant_use_now"), "error")
        return false
    end

    -- The client callback yields: a session may have started meanwhile
    return not sessions[source]
end

local function useGrinder(source, item, product)
    if not Modules.Server.Inventory.HasItem(source, product.consumes, 1) then
        return Notify(source, locale("notify_need_item", locale("item_" .. product.consumes)), "error")
    end

    local produces = product.produces or {}
    if not produces.item or not Modules.Server.Inventory.CanCarryItem(source, produces.item, produces.count or 1) then
        return Notify(source, locale("notify_cant_carry"), "error")
    end

    local fromSlot, purity = getFirstStack(source, product.consumes)
    if not Modules.Server.Inventory.RemoveItem(source, product.consumes, 1, fromSlot) then return end
    if not Modules.Server.Inventory.AddItem(source, produces.item, produces.count or 1, purity and PurityMetadata(purity) or nil) then
        Modules.Server.Inventory.AddItem(source, product.consumes, 1, purity and PurityMetadata(purity) or nil)
        return Notify(source, locale("notify_cant_carry"), "error")
    end
    playOnce(source, item, product)
end

local function useEdible(source, item, slot, product, purity)
    if not Modules.Server.Inventory.RemoveItem(source, item, 1, slot) then return end
    playOnce(source, item, product)
    notifyPurity(source, purity)

    local gain = Purity.scaleGain(lib.table.deepclone(product.gain), purity)
    local eater = Framework.Server.GetPlayerIdentifier(source)
    SetTimeout((tonumber(product.delaySeconds) or 0) * 1000, function()
        -- Only the character who ate it: the player may have switched characters during the delay
        if not GetPlayerName(source) or Framework.Server.GetPlayerIdentifier(source) ~= eater then return end
        applyUse(source, product.substance, gain)
        rollSideEffect(source, purity)
    end)
end

--- Removes what a puff session uses up; returns whether it was taken and the purity the session runs at
local function takeSessionItem(source, item, slot, product, purity)
    if product.kind ~= "tool" then
        return Modules.Server.Inventory.RemoveItem(source, item, 1, slot), purity
    end

    if not Modules.Server.Inventory.HasItem(source, product.consumes, 1) then
        Notify(source, locale("notify_need_item", locale("item_" .. product.consumes)), "error")
        return false
    end
    local fromSlot, stackPurity = getFirstStack(source, product.consumes)
    return Modules.Server.Inventory.RemoveItem(source, product.consumes, 1, fromSlot), stackPurity
end

local function startPuffSession(source, item, slot, product, purity)
    local taken
    taken, purity = takeSessionItem(source, item, slot, product, purity)
    if not taken then return end

    local copy = lib.table.deepclone(product)
    sessions[source] = {
        item = item,
        product = copy,
        seq = 0,
        left = math.max(1, math.floor(tonumber(copy.puffs) or 1)),
        lastPuff = GetGameTimer(),
        purity = purity,
    }
    notifyPurity(source, purity)

    Debug("info", "player %s started %s (%s)", source, item, locale(product.label))
    TriggerClientEvent("hype-addictions:client:session-start", source, item, copy, sessions[source].left)
end

local function startSession(source, item, slot, metadata)
    local product = GetSettings("products")[item]
    if not product then return Notify(source, locale("notify_item_unusable"), "error") end

    if not canStartUsing(source) then return end

    if product.kind == "grinder" then return useGrinder(source, item, product) end

    local purity = Purity.read(type(metadata) == "table" and metadata.purity or nil)

    if product.kind == "edible" then return useEdible(source, item, slot, product, purity) end

    startPuffSession(source, item, slot, product, purity)
end

local function registerProductItems()
    if Modules.Server.Inventory.Name == "ox_inventory" then return end

    for item in pairs(GetSettings("products")) do
        if not registeredItems[item] then
            registeredItems[item] = true
            Framework.Server.RegisterUsableItem(item, function(source, data)
                startSession(source, item, data and data.slot, data and data.metadata)
            end)
        end
    end
end

--- ox_inventory item export: every usable item of this resource goes through here
local function useItem(event, item, inventory, slot)
    if event ~= "usingItem" then return end

    local source, name = tonumber(inventory and inventory.id), item and item.name
    if not source or not name then return false end

    local slotData = inventory.items and inventory.items[slot]
    local metadata = slotData and slotData.metadata or nil

    if GetSettings("products")[name] then
        startSession(source, name, slot, metadata)
    elseif GetSettings("medicines")[name] then
        UseMedicine(source, name)
    elseif not UseTestItem(source, name) and not UsePhoneItem(source, name, slot, metadata) then
        Notify(source, locale("notify_item_unusable"), "error")
    end

    return false
end

local function onSettingsChanged(section)
    if section == "products" then registerProductItems() end
end

local function takePuff(source, seq)
    local session = sessions[source]
    if not session then return false, "no_session" end
    if seq ~= session.seq + 1 then return false, "bad_seq" end

    local now = GetGameTimer()
    if now - session.lastPuff < (tonumber(session.product.puffMs) or 2500) - 250 then
        return false, "too_fast"
    end

    session.seq = seq
    session.lastPuff = now
    session.left = session.left - 1

    local blackout = applyUse(source, session.product.substance, Purity.scaleGain(session.product.gain, session.purity))
    if blackout then return true, { left = 0, finished = true } end
    rollSideEffect(source, session.purity)

    local left = session.left
    if left <= 0 then endSession(source) end

    return true, { left = left, finished = left <= 0 }
end

local function onSessionStop()
    if GetInvokingResource() then return end
    endSession(source)
end

local function clearPlayer(playerId)
    sessions[playerId] = nil
    Blackouts[playerId] = nil
    busyUntil[playerId] = nil
end

local function onPlayerDropped()
    clearPlayer(source)
end

AddEventHandler("hype-addictions:server:ready", registerProductItems)
AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)

exports("useItem", useItem)

lib.callback.register("hype-addictions:server:puff", takePuff)

RegisterNetEvent("hype-addictions:server:session-stop", onSessionStop)

AddEventHandler("playerDropped", onPlayerDropped)
AddEventHandler("hype-addictions:server:player-unloaded", clearPlayer)
