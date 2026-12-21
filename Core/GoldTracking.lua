local addonName, ns = ...
local Tracking = ns.Tracking
local lastMoney
local itemCounts = {}
local pendingBagValuation = {}
local pendingItemLoads, processedItemLoads = {}, {}
local processingItemLoads = false
local merchantOpen, merchantClosing, saleReconcileQueued = false, false, false
local vendorMoneyDelta, pendingSaleCounts = 0, {}
local saleExpiryGeneration = 0
local function formatPattern(template)
    local parts, quantityCapture, captures = {}, nil, 0
    local index = 1
    while index <= #template do
        local character = template:sub(index, index)
        local placeholder = template:sub(index, index + 1)
        if placeholder == "%s" then
            captures = captures + 1
            parts[#parts + 1] = "(.-)"
            index = index + 2
        elseif placeholder == "%d" then
            captures = captures + 1
            quantityCapture = captures
            parts[#parts + 1] = "(%d+)"
            index = index + 2
        else
            if character:match("[%^%$%(%)%%%.%[%]%*%+%-%?]") then character = "%" .. character end
            parts[#parts + 1] = character
            index = index + 1
        end
    end
    return "^" .. table.concat(parts) .. "$", quantityCapture
end

local function parseLootMessage(message)
    if type(message) ~= "string" or (type(issecretvalue) == "function" and issecretvalue(message)) then return nil end
    local rawItemID = message:match("|Hitem:(%d+)")
    local itemID = ns.Utils.NonNegative(rawItemID)
    if not itemID or itemID == 0 then return nil end

    local templates = {}
    if LOOT_ITEM_SELF_MULTIPLE then templates[#templates + 1] = LOOT_ITEM_SELF_MULTIPLE end
    if LOOT_ITEM_PUSHED_SELF_MULTIPLE then templates[#templates + 1] = LOOT_ITEM_PUSHED_SELF_MULTIPLE end
    if LOOT_ITEM_SELF then templates[#templates + 1] = LOOT_ITEM_SELF end
    if LOOT_ITEM_PUSHED_SELF then templates[#templates + 1] = LOOT_ITEM_PUSHED_SELF end
    if LOOT_ITEM_CREATED_SELF then templates[#templates + 1] = LOOT_ITEM_CREATED_SELF end
    for _, template in ipairs(templates) do
        if type(template) == "string" then
            local pattern, quantityCapture = formatPattern(template)
            local captures = { message:match(pattern) }
            if captures[1] ~= nil then
                local quantity = quantityCapture and ns.Utils.NonNegative(captures[quantityCapture]) or 1
                return itemID, quantity and quantity > 0 and quantity or 1, captures[1]
            end
        end
    end
    return nil
end

local function reconcileVendorSales()
    saleReconcileQueued = false
    if not merchantOpen or not ns.started then return end
    local availableMoney = vendorMoneyDelta
    local soldAny = false
    for itemID, quantity in pairs(pendingSaleCounts) do
        local tracked, _, _, vendorPrice = ns.Database.GetTrackedItem("totals", itemID)
        if vendorPrice == nil then vendorPrice = select(3, ns.API.GetItemDetails(itemID)) end
        local sellable = vendorPrice ~= nil and math.min(quantity, tracked or 0) or 0
        if vendorPrice and vendorPrice > 0 then
            sellable = math.min(sellable, math.floor(availableMoney / vendorPrice))
        end
        if sellable > 0 then
            local consumed = ns.Database.ConsumeSoldItems(itemID, sellable)
            availableMoney = math.max(0, availableMoney - consumed * (vendorPrice or 0))
            soldAny = soldAny or consumed > 0
            pendingSaleCounts[itemID] = quantity - consumed > 0 and quantity - consumed or nil
        end
    end
    vendorMoneyDelta = availableMoney
    if soldAny then ns:FireCallback("TRACKING_CHANGED") end
    if merchantClosing then
        merchantOpen, merchantClosing = false, false
        vendorMoneyDelta, pendingSaleCounts = 0, {}
    elseif vendorMoneyDelta > 0 or next(pendingSaleCounts) then
        saleExpiryGeneration = saleExpiryGeneration + 1
        local generation = saleExpiryGeneration
        C_Timer.After(2, function()
            if generation == saleExpiryGeneration and merchantOpen then
                vendorMoneyDelta, pendingSaleCounts = 0, {}
            end
        end)
    end
end

local function queueSaleReconcile()
    if saleReconcileQueued then return end
    saleReconcileQueued = true
    C_Timer.After(0, reconcileVendorSales)
end

function Tracking.SetMoneyBaseline() lastMoney = ns.API.GetMoney() end

function Tracking.SetItemBaselines()
    itemCounts = {}
    for _, itemID in ipairs(ns.Database.GetTrackedItemIDs()) do
        itemCounts[itemID] = ns.API.GetItemCount(itemID)
    end
end

function Tracking.ResetBaselines()
    Tracking.SetMoneyBaseline()
    Tracking.SetXPBaseline()
    Tracking.SetItemBaselines()
end

function Tracking.TrackMoney()
    if not ns.started then return end
    ns.Zones.Refresh()
    local money = ns.API.GetMoney()
    local previous = lastMoney
    lastMoney = money
    if money and previous and ns.Database.GetSetting("enableGoldTracking") then
        local delta = money - previous
        local key = delta >= 0 and "moneyCopper" or "moneySpentCopper"
        if delta ~= 0 then
            ns.Database.AddData("totals", key, math.abs(delta))
            if ns.Database.IsGoldSessionRunning() then
                ns.Database.AddData("session", key, math.abs(delta))
            end
            ns:FireCallback("TRACKING_CHANGED")
        end
        if delta > 0 and merchantOpen then
            vendorMoneyDelta = vendorMoneyDelta + delta
            queueSaleReconcile()
        end
    end
    -- Invalid samples break continuity. Never turn an API error into a fake expense.
end

function Tracking.TrackLootMessage(message)
    if not ns.started or not ns.Database.GetSetting("enableGoldTracking") then return end
    local itemID, quantity, link = parseLootMessage(message)
    if not itemID then return end
    ns.Zones.Refresh()
    local price, quality, vendorPrice = ns.API.GetItemDetails(itemID, link)
    if ns.Database.AddItemLoot(itemID, quantity, price, quality, vendorPrice) then
        pendingBagValuation[itemID] = link
        if itemCounts[itemID] == nil then itemCounts[itemID] = ns.API.GetItemCount(itemID) end
        if price == nil or quality == nil then ns.API.RequestItemData(itemID) end
        ns:FireCallback("TRACKING_CHANGED")
    end
end

local function processItemLoads()
    -- Price APIs can synchronously fire item-load events, including for the item being processed.
    while next(pendingItemLoads) do
        local itemID = next(pendingItemLoads)
        pendingItemLoads[itemID], processedItemLoads[itemID] = nil, true
        if ns.Database.HasTrackedItemData(itemID) then
            local price, quality, vendorPrice = ns.API.GetItemDetails(itemID)
            local changed = price ~= nil and ns.Database.SetItemPrice(itemID, price, vendorPrice)
            if quality ~= nil and ns.Database.ResolveItemQuality(itemID, quality) then changed = true end
            if changed then ns:FireCallback("TRACKING_CHANGED") end
        end
    end
end

function Tracking.ItemDataLoaded(itemID, success)
    itemID = ns.Utils.NonNegative(itemID)
    if not ns.started or not success or not itemID or processedItemLoads[itemID]
        or not ns.Database.HasTrackedItemData(itemID) then return end
    pendingItemLoads[itemID] = true
    if processingItemLoads then return end
    processingItemLoads = true
    local ok, err = pcall(processItemLoads)
    processingItemLoads = false
    pendingItemLoads, processedItemLoads = {}, {}
    if not ok then error(err, 0) end
end

function Tracking.RequestPendingItemData()
    local ids, valuations = {}, {}
    for _, itemID in ipairs(ns.Database.GetPendingQualityIDs()) do ids[itemID] = true end
    for _, itemID in ipairs(ns.Database.GetTrackedItemIDs()) do
        local _, _, _, vendorPrice, quality = ns.Database.GetTrackedItem("totals", itemID)
        if vendorPrice == nil or quality == nil then ids[itemID] = true end
    end

    for itemID in pairs(ids) do
        local price, quality, vendorPrice = ns.API.GetItemDetails(itemID, pendingBagValuation[itemID])
        valuations[#valuations + 1] = {
            itemID = itemID, price = price, quality = quality, vendorPrice = vendorPrice,
        }
        if price == nil or quality == nil then ns.API.RequestItemData(itemID) end
    end
    ns.Database.SetItemValuations(valuations)
end

local function revalueTrackedItems()
    local valuations = {}
    for _, itemID in ipairs(ns.Database.GetTrackedItemIDs()) do
        local price, quality, vendorPrice = ns.API.GetItemDetails(itemID, pendingBagValuation[itemID])
        if price == nil then
            vendorPrice = select(4, ns.Database.GetTrackedItem("totals", itemID))
            price = vendorPrice
            ns.API.RequestItemData(itemID)
        end
        valuations[#valuations + 1] = {
            itemID = itemID, price = price, quality = quality, vendorPrice = vendorPrice,
        }
    end
    if ns.Database.SetItemValuations(valuations) then ns:FireCallback("TRACKING_CHANGED") end
end
ns:RegisterCallback("WORLD_READY", revalueTrackedItems)

function Tracking.TrackItemCounts()
    if not ns.started then return end
    local changed = false
    for _, itemID in ipairs(ns.Database.GetTrackedItemIDs()) do
        local current = ns.API.GetItemCount(itemID)
        local previous = itemCounts[itemID]
        if current ~= nil and previous ~= nil and merchantOpen and ns.Database.GetSetting("enableGoldTracking")
            and previous > current then
            pendingSaleCounts[itemID] = (pendingSaleCounts[itemID] or 0) + previous - current
            queueSaleReconcile()
        end
        itemCounts[itemID] = current
        if pendingBagValuation[itemID] then
            local price, quality, vendorPrice = ns.API.GetItemDetails(itemID)
            if price ~= nil and ns.Database.SetItemPrice(itemID, price, vendorPrice) then changed = true end
            if quality ~= nil and ns.Database.ResolveItemQuality(itemID, quality) then changed = true end
            pendingBagValuation[itemID] = nil
        end
    end
    if changed then ns:FireCallback("TRACKING_CHANGED") end
end

function Tracking.MerchantOpened()
    merchantOpen, merchantClosing = true, false
    saleExpiryGeneration = saleExpiryGeneration + 1
    vendorMoneyDelta, pendingSaleCounts = 0, {}
    Tracking.SetItemBaselines()
end

function Tracking.MerchantClosed()
    if not merchantOpen then return end
    merchantClosing = true
    queueSaleReconcile()
end

function ns:ResetGoldSession()
    if not self.started then
        self:Message("NOT_READY"); return
    end
    -- Settle the previous farm interval into lifetime totals before clearing it.
    Tracking.TrackMoney()
    self.Database.ResetGoldSession()
    Tracking.SetMoneyBaseline()
    self:FireCallback("SESSION_CHANGED")
    self:Message("GOLD_RESET")
end

function ns:SetGoldSessionRunning(running)
    if not self.started then
        self:Message("NOT_READY"); return
    end
    Tracking.TrackMoney()
    if self.Database.SetGoldSessionRunning(running) then
        self:FireCallback("SESSION_CHANGED")
    end
end

ns:RegisterCallback("SETTINGS_CHANGED", function(key)
    if key == "enableGoldTracking" then
        merchantOpen, merchantClosing = false, false
        pendingBagValuation = {}
        vendorMoneyDelta, pendingSaleCounts = 0, {}
        saleExpiryGeneration = saleExpiryGeneration + 1
        Tracking.SetMoneyBaseline()
        Tracking.SetItemBaselines()
    elseif (key == "useAuctionator" or key == "useTSM" or key:match("^goldPrice_q%d_")) and ns.started then
        revalueTrackedItems()
    end
end)
