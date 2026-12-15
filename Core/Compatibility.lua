local addonName, ns = ...
local API = {}
ns.API = API

local function numberFrom(getter, ...)
    if type(getter) ~= "function" then return nil end
    local ok, value = pcall(getter, ...)
    if not ok then return nil end
    return ns.Utils.NonNegative(value)
end

function API.GetMoney() return numberFrom(GetMoney) end

function API.GetUnitXP() return numberFrom(UnitXP, "player") end

function API.GetUnitXPMax() return numberFrom(UnitXPMax, "player") end

function API.GetUnitLevel()
    local level = numberFrom(UnitLevel, "player")
    return level and level > 0 and level or nil
end

function API.GetPlayerName()
    local ok, value = pcall(UnitName, "player")
    if not ok or (type(issecretvalue) == "function" and issecretvalue(value)) then return ns.L.UNKNOWN end
    return type(value) == "string" and value or ns.L.UNKNOWN
end

function API.IsMaxLevel()
    local level = API.GetUnitLevel()
    local maximum = numberFrom(GetMaxPlayerLevel)
    return level ~= nil and maximum ~= nil and maximum > 0 and level >= maximum
end

function API.RequestPlayedTime()
    if type(RequestTimePlayed) ~= "function" then return false end
    return pcall(RequestTimePlayed)
end
