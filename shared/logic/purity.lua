local Purity = {}

local LOW_BELOW <const> = 40
local HIGH_FROM <const> = 70

function Purity.read(value)
    value = tonumber(value)
    if not value or value ~= value then return nil end
    return math.floor(math.max(0, math.min(100, value)) + 0.5)
end

function Purity.tier(purity)
    if purity < LOW_BELOW then return "low" end
    if purity < HIGH_FROM then return "medium" end
    return "high"
end

function Purity.scaleGain(gain, purity)
    if not purity then return gain end

    local level = 0.6 + 0.8 * purity / 100
    local excess = 1 + math.max(0, 50 - purity) / 50 * 0.6

    return {
        puffs = gain.puffs,
        level = (tonumber(gain.level) or 0) * level,
        excess = (tonumber(gain.excess) or 0) * excess,
    }
end

function Purity.sideEffectChance(purity)
    if not purity then return 0 end
    return math.max(0, 45 - purity) / 100 * 0.6
end

function Purity.roll(range, random)
    if type(range) ~= "table" or (tonumber(range.max) or 0) <= 0 then return nil end
    local low = math.floor(math.max(0, math.min(100, tonumber(range.min) or 0)))
    local high = math.floor(math.max(low, math.min(100, tonumber(range.max) or low)))
    return random(low, high)
end

return Purity
