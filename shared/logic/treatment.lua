local M = {}

local function cure(record)
    record.addicted = false
    record.level = 0
    record.puffs = 0
    record.treatment = nil
    return record
end

function M.applyLegalDose(record, med)
    if not record.addicted then return record, "not_addicted" end

    if not record.treatment then
        record.treatment = { doses = 1, elapsed = 0 }
        if med.doses <= 1 then return cure(record), "cured" end
        return record, "started"
    end

    if record.treatment.elapsed < med.minGapMinutes then return record, "too_soon" end

    record.treatment.doses = record.treatment.doses + 1
    record.treatment.elapsed = 0

    if record.treatment.doses >= med.doses then return cure(record), "cured" end
    return record, "progress"
end

function M.applyIllegal(record)
    if not record.addicted then return record, "not_addicted" end
    return cure(record), "cured"
end

function M.tick(record, med, minutes)
    if not record.treatment then return record end

    record.treatment.elapsed = record.treatment.elapsed + minutes
    if record.treatment.elapsed > med.maxGapMinutes then
        record.treatment = nil
    end

    return record
end

function M.intensity(record, med)
    if not record.treatment then return 1 end
    return med.intensity[record.treatment.doses] or 1
end

return M
