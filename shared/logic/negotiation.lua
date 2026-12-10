local M = {}

local function round(value)
    return math.floor(value + 0.5)
end

function M.open(product, roll, patience)
    local low, high = product.minFactor[1], product.minFactor[2]
    local factor = low + (high - low) * math.max(0, math.min(1, roll))

    return {
        item = product.item,
        ask = product.basePrice,
        min = round(product.basePrice * factor),
        insult = product.basePrice * product.insultFactor,
        patience = patience,
    }
end

function M.offer(haggle, amount, total)
    local unit = total / amount

    if unit >= haggle.min then
        haggle.agreed = total
        return haggle, "accept"
    end

    if unit < haggle.insult then
        haggle.patience = haggle.patience - 2
        return haggle, haggle.patience <= 0 and "angry" or "insult"
    end

    haggle.patience = haggle.patience - 1
    if haggle.patience <= 0 then return haggle, "angry" end

    haggle.ask = math.max(haggle.min, math.floor((haggle.ask + unit) / 2))
    haggle.counterTotal = haggle.ask * amount
    return haggle, "counter"
end

function M.acceptAsk(haggle, amount)
    haggle.agreed = haggle.ask * amount
    return haggle
end

return M
