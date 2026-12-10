local registered = {}

local function wrongMedicine(source)
    Notify(source, locale("notify_med_wrong"), "error")
    TriggerClientEvent("hype-addictions:client:side-effect", source, "vomit")
end

function UseMedicine(source, item)
    local medicine = GetSettings("medicines")[item]
    if not medicine or not GetSettings("substances")[medicine.substance] then
        return Notify(source, locale("notify_item_unusable"), "error")
    end
    if Blackouts[source] then return end

    local core = exports['hype-core']
    local record = lib.table.deepclone(GetRecord(source, medicine.substance))

    if medicine.kind == "legal" then
        local result
        record, result = Treatment.applyLegalDose(record, medicine.legal)

        if result == "too_soon" then
            return Notify(source, locale("notify_med_too_soon"), "error")
        end

        if not core:RemoveItem(source, item, 1) then return end

        if result == "not_addicted" then return wrongMedicine(source) end

        if result == "cured" then
            Notify(source, locale("notify_med_cured"), "success")
        else
            Notify(source, locale("notify_med_progress", record.treatment.doses, medicine.legal.doses), "inform")
        end

        return UpdateRecord(source, medicine.substance, record)
    end

    if not core:RemoveItem(source, item, 1) then return end

    local result
    record, result = Treatment.applyIllegal(record)
    if result == "not_addicted" then return wrongMedicine(source) end

    Notify(source, locale("notify_med_cured"), "success")
    UpdateRecord(source, medicine.substance, record)

    if math.random() < (tonumber(medicine.sideEffectChance) or 0) then
        TriggerClientEvent("hype-addictions:client:side-effect", source, math.random() < 0.5 and "faint" or "blur")
    end
end

function RegisterMedicineItems()
    if GetResourceState("ox_inventory") == "started" then return end

    for item in pairs(GetSettings("medicines")) do
        if not registered[item] then
            registered[item] = true
            exports['hype-core']:RegisterUsableItem(item, function(source)
                UseMedicine(source, item)
            end)
        end
    end
end

AddEventHandler("hype-addictions:server:ready", RegisterMedicineItems)

AddEventHandler("hype-addictions:settings-changed", function(section)
    if section == "medicines" then RegisterMedicineItems() end
end)
