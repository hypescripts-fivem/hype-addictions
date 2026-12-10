local Config <const> = require "config.config"

local DEBUG_STATUS <const> = {
    success = "^2[SUCCESS]^0",
    error = "^1[ERROR]^0",
    warning = "^3[WARNING]^0",
    info = "^4[INFO]^0",
}

local CONTEXT <const> = IsDuplicityVersion() and "SERVER" or "CLIENT"

--- Prints a debug line when Config.Debug is on. Extra arguments are formatted into the message.
---@param status "success"|"error"|"warning"|"info"|string
---@param message any
---@param ... any
---@return nil
function Debug(status, message, ...)
    if not Config.Debug then return end

    local prefix = DEBUG_STATUS[status] or ("^7[" .. tostring(status) .. "]^0")
    local body = tostring(message or "")

    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, body, ...)
        body = ok and formatted or body
    end

    print("[DEBUG:" .. CONTEXT .. "] " .. prefix .. " " .. body)
end

--- Splits a string on any of the delimiter characters and trims each part.
---@param inputString string
---@param delimiter string
---@return string[]
function SplitString(inputString, delimiter)
    local result = {}
    local pattern = "([^" .. delimiter .. "]+)"

    for match in string.gmatch(inputString, pattern) do
        local trimmedMatch = string.gsub(match, "^%s*(.-)%s*$", "%1")
        result[#result + 1] = trimmedMatch
    end

    return result
end

---@param value string?
---@return string
function TrimString(value)
    return (string.gsub(value or "", "^%s*(.-)%s*$", "%1"))
end

---@param value number
---@param decimals integer?
---@return number
function Round(value, decimals)
    local multiplier = 10 ^ (decimals or 0)
    return math.floor(value * multiplier + 0.5) / multiplier
end

---@param value number
---@param min number
---@param max number
---@return number
function Clamp(value, min, max)
    if value < min then return min end
    if value > max then return max end
    return value
end

---@param tbl table
---@param value any
---@return boolean
function TableContains(tbl, value)
    for _, v in pairs(tbl) do
        if v == value then return true end
    end

    return false
end

--- Counts every key of a table, not only the array part.
---@param tbl table
---@return integer
function TableSize(tbl)
    local count = 0
    for _ in pairs(tbl) do count = count + 1 end
    return count
end

---@generic T
---@param tbl T
---@return T
function DeepCopy(tbl)
    if type(tbl) ~= "table" then return tbl end

    local copy = {}
    for key, value in pairs(tbl) do
        copy[key] = type(value) == "table" and DeepCopy(value) or value
    end

    return copy
end

--- Returns a deep copy of target with the top level keys of source written over it.
---@param target table
---@param source table?
---@return table
function MergeTable(target, source)
    local result = DeepCopy(target)

    for key, value in pairs(source or {}) do
        result[key] = value
    end

    return result
end

--- Formats an amount with thousands separators, e.g. "$1,234".
---@param amount number?
---@param currency string? "$" by default.
---@return string
function FormatMoney(amount, currency)
    local formatted = tostring(math.floor(math.abs(amount or 0)))

    while true do
        local replacements
        formatted, replacements = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
        if replacements == 0 then break end
    end

    return ("%s%s%s"):format((amount or 0) < 0 and "-" or "", currency or "$", formatted)
end
