local Addiction <const> = require "shared.logic.addiction"
local Purity <const> = require "shared.logic.purity"

local sessions = {}

Blackouts = {}

local busyUntil = {}

local registered = {}

local function isOnline(source)
    return GetPlayerName(source) ~= nil
end

local function endSession(source, reason)
    if not sessions[source] then return end
    sessions[source] = nil
    if reason then TriggerClientEvent("hype-addictions:client:session-ended", source, reason) end
end

function ApplyUse(source, substance, gain)
    local cfg = GetSettings("substances")[substance]
    if not cfg or not isOnline(source) then return false end

    RecordUse(source, substance, gain)

    local record, events = Addiction.applyUse(GetRecord(source, substance), cfg, gain)

    if events.becameAddicted then Notify(source, locale("notify_addicted", locale(cfg.label)), "warning") end
    if events.treatmentReset then Notify(source, locale("notify_treatment_reset"), "error") end

    local blackout = Addiction.shouldBlackout(record, cfg)
    if blackout then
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

    UpdateRecord(source, substance, record)
    return blackout
end

function PurityMetadata(purity)
    return { purity = purity, description = locale("purity_meta", locale("purity_" .. Purity.tier(purity)), purity) }
end

local function rollSideEffect(source, purity)
    if math.random() >= Purity.sideEffectChance(purity) then return end
    TriggerClientEvent("hype-addictions:client:side-effect", source, math.random() < 0.7 and "cough" or "nausea")
end

local function firstStack(source, item)
    local entry = exports['hype-core']:GetItemSlots(source, item)[1]
    if not entry then return nil end
    return entry.slot, Purity.read(entry.metadata and entry.metadata.purity)
end

function StartSession(source, item, slot, metadata)
    local product = GetSettings("products")[item]
    if not product then return Notify(source, locale("notify_item_unusable"), "error") end

    if sessions[source] or (busyUntil[source] or 0) > GetGameTimer() then
        return Notify(source, locale("notify_already_using"), "error")
    end
    if Blackouts[source] then return end

    local options = GetSettings("general").session
    if not options.allowInVehicle and GetVehiclePedIsIn(GetPlayerPed(source), false) ~= 0 then
        return Notify(source, locale("notify_cant_use_now"), "error")
    end
    if not lib.callback.await("hype-addictions:client:can-start", source) then
        return Notify(source, locale("notify_cant_use_now"), "error")
    end
    if sessions[source] then return end

    local core = exports['hype-core']
    local label = locale(product.label)

    if product.kind == "grinder" then
        if not core:HasItem(source, product.consumes, 1) then
            return Notify(source, locale("notify_need_item", locale("item_" .. product.consumes)), "error")
        end

        local produces = product.produces or {}
        if not produces.item or not core:CanCarryItem(source, produces.item, produces.count or 1) then
            return Notify(source, locale("notify_cant_carry"), "error")
        end

        local fromSlot, purity = firstStack(source, product.consumes)
        if not core:RemoveItem(source, product.consumes, 1, fromSlot) then return end
        if not core:AddItem(source, produces.item, produces.count or 1, purity and PurityMetadata(purity) or nil) then
            core:AddItem(source, product.consumes, 1, purity and PurityMetadata(purity) or nil)
            return Notify(source, locale("notify_cant_carry"), "error")
        end
        busyUntil[source] = GetGameTimer() + (tonumber(product.useMs) or 5000)
        TriggerClientEvent("hype-addictions:client:play-once", source, item, product)
        return
    end

    local purity = Purity.read(type(metadata) == "table" and metadata.purity or nil)

    if product.kind == "edible" then
        if not core:RemoveItem(source, item, 1, slot) then return end
        busyUntil[source] = GetGameTimer() + (tonumber(product.useMs) or 5000)
        TriggerClientEvent("hype-addictions:client:play-once", source, item, product)
        if purity then Notify(source, locale("purity_meta", locale("purity_" .. Purity.tier(purity)), purity), "inform") end

        local gain = Purity.scaleGain(lib.table.deepclone(product.gain), purity)
        local eater = core:GetPlayerIdentifier(source)
        SetTimeout((tonumber(product.delaySeconds) or 0) * 1000, function()
            -- Only the character who ate it: the player may have switched characters during the delay
            if not GetPlayerName(source) or core:GetPlayerIdentifier(source) ~= eater then return end
            ApplyUse(source, product.substance, gain)
            rollSideEffect(source, purity)
        end)
        return
    end

    if product.kind == "tool" then
        if not core:HasItem(source, product.consumes, 1) then
            return Notify(source, locale("notify_need_item", locale("item_" .. product.consumes)), "error")
        end
        local fromSlot
        fromSlot, purity = firstStack(source, product.consumes)
        if not core:RemoveItem(source, product.consumes, 1, fromSlot) then return end
    elseif not core:RemoveItem(source, item, 1, slot) then
        return
    end

    local copy = lib.table.deepclone(product)
    sessions[source] = {
        item = item,
        product = copy,
        seq = 0,
        left = math.max(1, math.floor(tonumber(copy.puffs) or 1)),
        lastPuff = GetGameTimer(),
        purity = purity,
    }
    if purity then Notify(source, locale("purity_meta", locale("purity_" .. Purity.tier(purity)), purity), "inform") end

    Debug("info", "player %s started %s (%s)", source, item, label)
    TriggerClientEvent("hype-addictions:client:session-start", source, item, copy, sessions[source].left)
end

function RegisterProductItems()
    if GetResourceState("ox_inventory") == "started" then return end

    for item in pairs(GetSettings("products")) do
        if not registered[item] then
            registered[item] = true
            exports['hype-core']:RegisterUsableItem(item, function(source, data)
                StartSession(source, item, data and data.slot, data and data.metadata)
            end)
        end
    end
end

AddEventHandler("hype-addictions:server:ready", RegisterProductItems)

exports("useItem", function(event, item, inventory, slot)
    if event ~= "usingItem" then return end

    local source, name = tonumber(inventory and inventory.id), item and item.name
    if not source or not name then return false end

    local slotData = inventory.items and inventory.items[slot]
    local metadata = slotData and slotData.metadata or nil

    if GetSettings("products")[name] then
        StartSession(source, name, slot, metadata)
    elseif GetSettings("medicines")[name] then
        UseMedicine(source, name)
    elseif UseTestItem(source, name) then
    elseif UsePhoneItem(source, name, slot, metadata) then
    else
        Notify(source, locale("notify_item_unusable"), "error")
    end

    return false
end)

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "products" then RegisterProductItems() end
end)

lib.callback.register("hype-addictions:server:puff", function(source, seq)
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

    local blackout = ApplyUse(source, session.product.substance, Purity.scaleGain(session.product.gain, session.purity))
    if blackout then return true, { left = 0, finished = true } end
    rollSideEffect(source, session.purity)

    local left = session.left
    if left <= 0 then endSession(source) end

    return true, { left = left, finished = left <= 0 }
end)

RegisterNetEvent("hype-addictions:server:session-stop", function()
    endSession(source)
end)

AddEventHandler("playerDropped", function()
    sessions[source] = nil
    Blackouts[source] = nil
    busyUntil[source] = nil
end)

AddEventHandler("hype-core:server:player-unloaded", function(playerId)
    sessions[playerId] = nil
    Blackouts[playerId] = nil
    busyUntil[playerId] = nil
end)
