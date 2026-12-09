local Addon = XPGoldGained or {}
XPGoldGained = Addon

Addon.Formatting = {}
local Formatting = Addon.Formatting

function Formatting.Copper(copper)
    copper = math.max(0, tonumber(copper) or 0)

    local gold = math.floor(copper / 10000)
    copper = copper % 10000
    local silver = math.floor(copper / 100)
    local remainingCopper = copper % 100

    return gold, silver, remainingCopper
end

function Formatting.Currency(copper)
    local gold, silver, remainingCopper = Formatting.Copper(copper)
    return gold .. "g " .. silver .. "s " .. remainingCopper .. "c"
end

function Formatting.Number(number)
    number = math.max(0, tonumber(number) or 0)

    local digits = tostring(math.floor(number))
    local formatted = digits

    while #formatted > 3 do
        local remainder = #formatted % 3
        if remainder == 0 then
            remainder = 3
        end

        formatted = digits:sub(1, remainder)
        for position = remainder + 1, #digits, 3 do
            formatted = formatted .. "," .. digits:sub(position, position + 2)
        end
        break
    end

    return formatted
end

function Formatting.XPPerHour(xp, elapsedSeconds)
    elapsedSeconds = tonumber(elapsedSeconds) or 0
    if elapsedSeconds <= 0 then
        return "0"
    end

    local xpPerHour = math.floor((xp / elapsedSeconds) * 3600)
    return Formatting.Number(xpPerHour)
end

function Formatting.Duration(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)

    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local remainingSeconds = seconds % 60

    return string.format("%02d:%02d:%02d", hours, minutes, remainingSeconds)
end

function Formatting.PlayedDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))

    local days = math.floor(seconds / 86400)
    seconds = seconds % 86400
    local hours = math.floor(seconds / 3600)
    seconds = seconds % 3600
    local minutes = math.floor(seconds / 60)
    local remainingSeconds = seconds % 60

    if days > 0 then
        return string.format("%dd %02dh %02dm %02ds", days, hours, minutes, remainingSeconds)
    end

    return string.format("%02dh %02dm %02ds", hours, minutes, remainingSeconds)
end

function Formatting.EstimatedDuration(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)

    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)

    if days > 0 then
        return string.format("%dd %02dh %02dm", days, hours, minutes)
    end

    return string.format("%02dh %02dm", hours, minutes)
end
