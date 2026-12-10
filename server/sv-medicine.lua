local registered = {}

local function rejectWrongMedicine(source)
    Notify(source, locale("notify_med_wrong"), "error")
    TriggerClientEvent("hype-addictions:client:side-effect", source, "vomit")
end

local function useLegalMedicine(source, item, medicine, record)
    local result
    record, result = Treatment.applyLegalDose(record, medicine.legal)

    if result == "too_soon" then
        return Notify(source, locale("notify_med_too_soon"), "error")
    end

    if not Modules.Server.Inventory.RemoveItem(source, item, 1) then return end

    if result == "not_addicted" then return rejectWrongMedicine(source) end

    if result == "cured" then
        Notify(source, locale("notify_med_cured"), "success")
    else
        Notify(source, locale("notify_med_progress", record.treatment.doses, medicine.legal.doses), "inform")
    end

    return UpdateRecord(source, medicine.substance, record)
end

local function useIllegalMedicine(source, item, medicine, record)
    if not Modules.Server.Inventory.RemoveItem(source, item, 1) then return end

    local result
    record, result = Treatment.applyIllegal(record)
    if result == "not_addicted" then return rejectWrongMedicine(source) end

    Notify(source, locale("notify_med_cured"), "success")
    UpdateRecord(source, medicine.substance, record)

    if math.random() < (tonumber(medicine.sideEffectChance) or 0) then
        TriggerClientEvent("hype-addictions:client:side-effect", source, math.random() < 0.5 and "faint" or "blur")
    end
end

---@param source number
---@param item string medicine item name
function UseMedicine(source, item)
    local medicine = GetSettings("medicines")[item]
    if not medicine or not GetSettings("substances")[medicine.substance] then
        return Notify(source, locale("notify_item_unusable"), "error")
    end
    if Blackouts[source] then return end

    local record = lib.table.deepclone(GetRecord(source, medicine.substance))

    if medicine.kind == "legal" then
        return useLegalMedicine(source, item, medicine, record)
    end
    useIllegalMedicine(source, item, medicine, record)
end

local function registerMedicineItems()
    if Modules.Server.Inventory.Name == "ox_inventory" then return end

    for item in pairs(GetSettings("medicines")) do
        if not registered[item] then
            registered[item] = true
            Framework.Server.RegisterUsableItem(item, function(source)
                UseMedicine(source, item)
            end)
        end
    end
end

local function onSettingsChanged(section)
    if section == "medicines" then registerMedicineItems() end
end

AddEventHandler("hype-addictions:server:ready", registerMedicineItems)
AddEventHandler("hype-addictions:settings-changed", onSettingsChanged)
