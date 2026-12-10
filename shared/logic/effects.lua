local Effects = {}

Effects.STAGES = { "withdrawal1", "withdrawal2", "withdrawal3", "overdose", "blackout" }

function Effects.pick(addictions)
    for _, addiction in ipairs(addictions) do
        if addiction.overdosed then return addiction.id, "overdose" end
    end

    local strongest, strongestId = 0, nil
    for _, addiction in ipairs(addictions) do
        local value = (addiction.tier or 0) * (addiction.intensity or 1)
        if value > strongest then strongest, strongestId = value, addiction.id end
    end

    local tier = math.min(3, math.floor(strongest + 0.5))
    if tier <= 0 then return nil, nil end
    return strongestId, "withdrawal" .. tier
end

function Effects.delay(range, random)
    if type(range) ~= "table" or (tonumber(range[2]) or 0) <= 0 then return nil end
    return random(math.floor(tonumber(range[1]) or 0), math.floor(tonumber(range[2])))
end

return Effects
