local addonName, ns = ...
local Utils = {}
ns.Utils = Utils

function Utils.Number(value)
    -- Check secrets before tonumber, comparisons, or formatting (pcall alone is not a guard).
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    local number = tonumber(value)
    if not number or number ~= number or number == math.huge or number == -math.huge then return nil end
    return number
end

function Utils.NonNegative(value, fallback)
    local number = Utils.Number(value)
    if not number or number < 0 or number > 9007199254740991 then return fallback end
    return math.floor(number)
end

function Utils.Setting(key, value)
    local rule = ns.Constants.Settings[key]
    if not rule then return nil end
    if type(rule.default) == "boolean" then
        if type(value) == "boolean" then return value end
        return rule.default
    end
    if type(rule.default) == "string" then
        if type(issecretvalue) == "function" and issecretvalue(value) then return rule.default end
        for _, allowed in ipairs(rule.values) do if value == allowed then return allowed end end
        return rule.default
    end
    local number = Utils.Number(value) or rule.default
    number = math.max(rule.min, math.min(rule.max, number))
    if rule.step then number = math.floor(number / rule.step + 0.5) * rule.step end
    return number
end

function Utils.Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, entry in pairs(value) do result[key] = Utils.Copy(entry) end
    return result
end

function Utils.FormatNumber(value)
    local digits = tostring(Utils.NonNegative(value, 0))
    local formatted = digits:reverse():gsub("(%d%d%d)", "%1" .. ns.L.NUMBER_SEPARATOR):reverse()
    return (formatted:gsub("^" .. (ns.L.NUMBER_SEPARATOR == "." and "%." or ns.L.NUMBER_SEPARATOR), ""))
end

function Utils.Currency(value)
    local signed = Utils.Number(value)
    value = Utils.NonNegative(signed and math.abs(signed), 0)
    local sign = signed and signed < 0 and value > 0 and "-" or ""
    return sign .. ns.L.CURRENCY:format(math.floor(value / 10000), math.floor(value / 100) % 100, value % 100)
end

function Utils.Duration(value)
    value = Utils.NonNegative(value, 0)
    local days = math.floor(value / 86400)
    local hours, minutes, seconds = math.floor(value / 3600) % 24, math.floor(value / 60) % 60, value % 60
    if days > 0 then return ns.L.DAYS_DURATION:format(days, hours, minutes, seconds) end
    return ns.L.DURATION:format(hours, minutes, seconds)
end
