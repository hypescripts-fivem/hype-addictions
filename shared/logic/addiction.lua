local M = {}

function M.new()
    return { puffs = 0, addicted = false, level = 0, excess = 0, treatment = nil }
end

function M.applyUse(record, cfg, use)
    local events = { becameAddicted = false, treatmentReset = false }

    if not record.addicted then
        record.puffs = record.puffs + (use.puffs or 0)

        if record.puffs >= cfg.puffsToAddict then
            record.addicted = true
            record.level = cfg.startLevel
            record.puffs = 0
            events.becameAddicted = true
        end

        return record, events
    end

    if record.level >= cfg.satietyAt then
        record.excess = math.min(100, record.excess + (use.excess or 0))
    end

    record.level = math.min(100, record.level + (use.level or 0))

    if record.treatment then
        record.treatment = nil
        events.treatmentReset = true
    end

    return record, events
end

function M.tick(record, cfg, minutes)
    if record.addicted then
        record.level = math.max(0, record.level - cfg.decayPerMinute * minutes)
    end

    record.excess = math.max(0, record.excess - cfg.excessDecayPerMinute * minutes)
    return record
end

function M.withdrawalTier(record, cfg)
    if not record.addicted then return 0 end

    local tiers = cfg.withdrawalTiers
    if record.level < tiers[3] then return 3 end
    if record.level < tiers[2] then return 2 end
    if record.level < tiers[1] then return 1 end
    return 0
end

function M.isOverdosed(record, cfg)
    return record.excess > cfg.overdoseAbove
end

function M.shouldBlackout(record, cfg)
    return record.excess >= cfg.blackoutAt
end

function M.afterBlackout(record, cfg)
    record.excess = cfg.excessAfterBlackout
    return record
end

return M
