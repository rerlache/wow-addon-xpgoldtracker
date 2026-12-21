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
    itemID = ns.Utils.NonNegative(itemID)
    if not itemID or itemID == 0 or type(C_Item) ~= "table" or type(C_Item.GetItemCount) ~= "function" then return nil end
    local ok, count = pcall(C_Item.GetItemCount, itemID)
    if not ok then return nil end
    return ns.Utils.NonNegative(count)
end

local function plainString(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    if type(value) == "number" then return tostring(value) end
    return type(value) == "string" and value ~= "" and value or nil
end

local function safeStrings(getter, ...)
    if type(getter) ~= "function" then return nil end
    local ok, first, second = pcall(getter, ...)
    if not ok then return nil end
    if type(issecretvalue) == "function" and issecretvalue(first) then first = nil end
    if type(issecretvalue) == "function" and issecretvalue(second) then second = nil end
    return type(first) == "string" and first ~= "" and first or nil,
        type(second) == "string" and second ~= "" and second or nil
end

function API.GetCharacter()
    local guid = safeStrings(UnitGUID, "player")
    if guid and (not guid:match("^[!-~]+$") or #guid > 128) then guid = nil end
    local realm = safeStrings(GetRealmName)
    local first, last = safeStrings(UnitName, "player")
    local function split(value)
        if not value then return nil, nil end
        local a, b = value:match("^%s*(%S+)%s*(.-)%s*$")
        return a, b ~= "" and b or nil
    end
    local firstPart, lastPart = split(first)
    if firstPart then first = firstPart end
    if lastPart then last = lastPart end
    local full, suffix = safeStrings(UnitFullName, "player")
    local fullFirst, fullLast = split(full)
    first, last = fullFirst or first, fullLast or last
    if suffix and suffix ~= realm then last = suffix end
    if last then
        last = last:match("^%s*(.-)%s*$")
        if last == "" or last == realm then last = nil end
    end
    local _, class = safeStrings(UnitClass, "player")
    local faction, factionName = safeStrings(UnitFactionGroup, "player")
    local raceName, race = safeStrings(UnitRace, "player")
    return {
        guid = guid,
        name = first and (last and first .. " " .. last or first) or nil,
        firstName = first, lastName = last, realm = realm, class = class,
        level = API.GetUnitLevel(), faction = faction or factionName, race = race or raceName,
    }
end

function API.GetZone()
    local id
    if type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function" then
        id = numberFrom(C_Map.GetBestMapForUnit, "player")
    end
    if not id or id == 0 then return "unknown" end
    local name = safeStrings(GetRealZoneText)
    local locale = safeStrings(GetLocale)
    return id, name, locale
end

function API.GetAddonVersion()
    if type(C_AddOns) ~= "table" or type(C_AddOns.GetAddOnMetadata) ~= "function" then return nil end
    local ok, version = pcall(C_AddOns.GetAddOnMetadata, addonName, "Version")
    return ok and plainString(version) or nil
end

function API.GetClientInfo()
    if type(GetBuildInfo) ~= "function" then return nil end
    local ok, version, build, _, interface = pcall(GetBuildInfo)
    if not ok then return nil end
    return plainString(version), plainString(build), plainString(interface)
end

function API.GetPlayerClass()
    if type(UnitClass) ~= "function" then return nil end
    local ok, _, classFile = pcall(UnitClass, "player")
    return ok and plainString(classFile) or nil
end

function API.IsAddonInstalled(name)
    if type(C_AddOns) ~= "table" or type(C_AddOns.GetAddOnInfo) ~= "function" then
        ns:WarnOnce("ADDON_DETECTION_ERROR")
        return false
    end
    local ok, installedName = pcall(C_AddOns.GetAddOnInfo, name)
    if not ok or (type(issecretvalue) == "function" and issecretvalue(installedName)) then
        ns:WarnOnce("ADDON_DETECTION_ERROR")
        return false
    end
    return type(installedName) == "string" and installedName ~= ""
end

local function isBoundInBags(itemID)
    if type(C_Container) ~= "table" or type(C_Container.GetContainerNumSlots) ~= "function"
        or type(C_Container.GetContainerItemID) ~= "function"
        or type(ItemLocation) ~= "table" or type(ItemLocation.CreateFromBagAndSlot) ~= "function"
        or type(C_Item.IsBound) ~= "function" then return false end
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local slots = numberFrom(C_Container.GetContainerNumSlots, bag) or 0
        for slot = 1, slots do
            if numberFrom(C_Container.GetContainerItemID, bag, slot) == itemID then
                local ok, location = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
                if not ok or not location or (type(issecretvalue) == "function" and issecretvalue(location)) then
                    return true
                else
                    local boundOK, bound = pcall(C_Item.IsBound, location)
                    if not boundOK or (type(issecretvalue) == "function" and issecretvalue(bound))
                        or type(bound) ~= "boolean" then return true end
                    if bound then return true end
                end
            end
        end
    end
    return false
end

function API.GetItemDetails(itemID, itemLink)
    itemID = ns.Utils.NonNegative(itemID)
    if not itemID or itemID == 0 or type(C_Item) ~= "table" or type(C_Item.GetItemInfo) ~= "function" then return nil end
    local result = { pcall(C_Item.GetItemInfo, itemID) }
    if not result[1] then return nil end
    local quality = ns.Utils.NonNegative(result[4])
    if quality and quality > 7 then quality = nil end
    local vendor = ns.Utils.NonNegative(result[12])
    local bindType = ns.Utils.NonNegative(result[15])
    if type(issecretvalue) == "function" and
        (issecretvalue(itemLink) or issecretvalue(result[15])) then return vendor, quality, vendor end
    local link = itemLink or result[3]
    if vendor == nil or quality == nil or quality == 0 or bindType == 1 or bindType == 4
        or isBoundInBags(itemID)
        or (type(issecretvalue) == "function" and issecretvalue(link)) or type(link) ~= "string" then
        return vendor, quality, vendor
    end
    local market, prefix = nil, "goldPrice_q" .. quality .. "_"
    if ns.Database.GetSetting("useAuctionator") and ns.Database.GetSetting(prefix .. "Auctionator")
        and API.IsAddonInstalled("Auctionator")
        and type(Auctionator) == "table" and type(Auctionator.API) == "table"
        and type(Auctionator.API.v1) == "table" then
        local price = numberFrom(Auctionator.API.v1.GetAuctionPriceByItemLink, addonName, link)
        if price and price > 0 then market = price end
    end
    if ns.Database.GetSetting("useTSM") and API.IsAddonInstalled("TradeSkillMaster")
        and type(TSM_API) == "table" and type(TSM_API.ToItemString) == "function"
        and type(TSM_API.GetCustomPriceValue) == "function" then
        local ok, itemString = pcall(TSM_API.ToItemString, link)
        if ok and not (type(issecretvalue) == "function" and issecretvalue(itemString))
            and type(itemString) == "string" then
            for _, source in ipairs(ns.Constants.TSMPriceSources) do
                if ns.Database.GetSetting(prefix .. source) then
                    local price = numberFrom(TSM_API.GetCustomPriceValue, source, itemString)
                    if price and price > 0 then market = market and math.min(market, price) or price end
                end
            end
        end
    end
    return math.max(vendor, market or 0), quality, vendor
end

function API.GetItemSellPrice(itemID)
    return API.GetItemDetails(itemID)
end

function API.RequestItemData(itemID)
    itemID = ns.Utils.NonNegative(itemID)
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
