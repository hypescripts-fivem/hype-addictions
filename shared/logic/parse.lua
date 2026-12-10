local M = {}

local function escapePattern(text)
    return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

function M.parse(text, products)
    local message = " " .. tostring(text or ""):lower() .. " "
    local result = {}

    for _, product in ipairs(products or {}) do
        for _, alias in ipairs(product.aliases or {}) do
            local word = escapePattern(tostring(alias):lower())
            if word ~= "" and message:find("%f[%w]" .. word .. "%f[%W]") then
                result.item = product.item
                break
            end
        end
        if result.item then break end
    end

    local price = message:match("%$%s*(%d+)") or message:match("(%d+)%s*%$") or message:match("(%d+)%s*doll?ar")
    if price then
        result.price = tonumber(price)
        message = message:gsub("%$%s*" .. price, " ", 1):gsub(price .. "%s*%$", " ", 1):gsub(price .. "%s*doll?ar", " ", 1)
    end

    local numbers = {}
    for number in message:gmatch("%d+") do
        numbers[#numbers + 1] = tonumber(number)
    end

    if result.price then
        result.amount = numbers[1]
    elseif #numbers >= 2 then
        result.amount, result.price = numbers[1], numbers[2]
    elseif #numbers == 1 then
        if result.item then result.amount = numbers[1] else result.price = numbers[1] end
    end

    return result
end

return M
