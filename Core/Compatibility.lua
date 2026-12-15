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

function API.GetRestedBonusXP()
    local exhaustion = numberFrom(GetXPExhaustion)
    if exhaustion == nil then return nil end
    -- GetXPExhaustion is spent by base XP plus the equal rested bonus.
    return math.floor(exhaustion / 2)
end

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

function API.GetItemCount(itemID)
    local itemID = ns.Utils.NonNegative(itemID)
    if not itemID or itemID == 0 or type(C_Item) ~= "table" or type(C_Item.GetItemCount) ~= "function" then return nil end
    local ok, count = pcall(C_Item.GetItemCount, itemID)
    if not ok then return nil end
    return ns.Utils.NonNegative(count)
end

function API.GetItemDetails(itemID)
    local itemID = ns.Utils.NonNegative(itemID)
    if not itemID or itemID == 0 or type(C_Item) ~= "table" or type(C_Item.GetItemInfo) ~= "function" then return nil end
    local result = { pcall(C_Item.GetItemInfo, itemID) }
    if not result[1] then return nil end
    local quality = ns.Utils.NonNegative(result[4])
    if quality and quality > 7 then quality = nil end
    return ns.Utils.NonNegative(result[12]), quality
end

function API.GetItemSellPrice(itemID)
    return API.GetItemDetails(itemID)
end

function API.RequestItemData(itemID)
    local itemID = ns.Utils.NonNegative(itemID)
    if not itemID or itemID == 0 or type(C_Item) ~= "table"
        or type(C_Item.RequestLoadItemDataByID) ~= "function" then
        return false
    end
    local ok = pcall(C_Item.RequestLoadItemDataByID, itemID)
    return ok
end

function API.RequestPlayedTime()
    if type(RequestTimePlayed) ~= "function" then return false end
    return pcall(RequestTimePlayed)
end
