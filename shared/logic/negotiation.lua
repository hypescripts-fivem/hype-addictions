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

function M.offer(h, amount, total)
    local unit = total / amount

    if unit >= h.min then
        h.agreed = total
        return h, "accept"
    end

    if unit < h.insult then
        h.patience = h.patience - 2
        return h, h.patience <= 0 and "angry" or "insult"
    end

    h.patience = h.patience - 1
    if h.patience <= 0 then return h, "angry" end

    h.ask = math.max(h.min, math.floor((h.ask + unit) / 2))
    h.counterTotal = h.ask * amount
    return h, "counter"
end

function M.acceptAsk(h, amount)
    h.agreed = h.ask * amount
    return h
end

return M
