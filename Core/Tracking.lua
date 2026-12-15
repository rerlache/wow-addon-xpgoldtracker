local addonName, ns = ...
local Tracking = {}
ns.Tracking = Tracking
local lastMoney, lastXP, lastXPMax, lastLevel
local xpQueued = false
local itemCounts = {}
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
                return itemID, quantity and quantity > 0 and quantity or 1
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
        local tracked, unitPrice, priceKnown = ns.Database.GetTrackedItem("totals", itemID)
        local sellable = priceKnown and math.min(quantity, tracked or 0) or 0
        if unitPrice and unitPrice > 0 then
            sellable = math.min(sellable, math.floor(availableMoney / unitPrice))
        end
        if sellable > 0 then
            local consumed = ns.Database.ConsumeSoldItems(itemID, sellable)
            availableMoney = math.max(0, availableMoney - consumed * (unitPrice or 0))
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

function Tracking.SetXPBaseline()
    lastXP, lastXPMax, lastLevel = ns.API.GetUnitXP(), ns.API.GetUnitXPMax(), ns.API.GetUnitLevel()
end

function Tracking.ResetBaselines()
    Tracking.SetMoneyBaseline()
    Tracking.SetXPBaseline()
    Tracking.SetItemBaselines()
end

function Tracking.TrackMoney()
    if not ns.started then return end
    local money = ns.API.GetMoney()
    local previous = lastMoney
    lastMoney = money
    if money and previous and ns.Database.GetSetting("enableGoldTracking") then
        local delta = money - previous
        local key = delta >= 0 and "moneyCopper" or "moneySpentCopper"
        if delta ~= 0 then
            ns.Database.AddData("totals", key, math.abs(delta))
            ns.Database.AddData("session", key, math.abs(delta))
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
    local itemID, quantity = parseLootMessage(message)
    if not itemID then return end
    local price = ns.API.GetItemSellPrice(itemID)
    if ns.Database.AddItemLoot(itemID, quantity, price) then
        if itemCounts[itemID] == nil then itemCounts[itemID] = ns.API.GetItemCount(itemID) end
        if price == nil then ns.API.RequestItemData(itemID) end
        ns:FireCallback("TRACKING_CHANGED")
    end
end

function Tracking.ItemDataLoaded(itemID, success)
    itemID = ns.Utils.NonNegative(itemID)
    if not ns.started or not success or not itemID then return end
    local price = ns.API.GetItemSellPrice(itemID)
    if price ~= nil and ns.Database.SetItemPrice(itemID, price) then
        ns:FireCallback("TRACKING_CHANGED")
    end
end

function Tracking.TrackItemCounts()
    if not ns.started then return end
    for _, itemID in ipairs(ns.Database.GetTrackedItemIDs()) do
        local current = ns.API.GetItemCount(itemID)
        local previous = itemCounts[itemID]
        if current ~= nil and previous ~= nil and merchantOpen and ns.Database.GetSetting("enableGoldTracking")
            and previous > current then
            pendingSaleCounts[itemID] = (pendingSaleCounts[itemID] or 0) + previous - current
            queueSaleReconcile()
        end
        itemCounts[itemID] = current
    end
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

function Tracking.TrackXP()
    if not ns.started then return end
    local xp, maximum, level = ns.API.GetUnitXP(), ns.API.GetUnitXPMax(), ns.API.GetUnitLevel()
    if xp == nil or maximum == nil or level == nil then
        local hadBaseline = lastXP ~= nil
        lastXP, lastXPMax, lastLevel = nil, nil, nil
        if hadBaseline then ns:FireCallback("TRACKING_CHANGED") end
        return
    end
    local gained = 0
    local leveled = lastLevel and level > lastLevel
    local changed = xp ~= lastXP or maximum ~= lastXPMax or level ~= lastLevel
    if ns.Database.GetSetting("enableXPTracking") and lastXP and lastXPMax and lastLevel then
        if leveled then
            gained = math.max(0, lastXPMax - lastXP) + xp
            ns.Database.SetData("session", "xpThisLevel", xp)
            if level > lastLevel + 1 then
                ns.Database.SetData("session", "xpIncomplete", true)
                ns:WarnOnce("XP_INCOMPLETE")
            end
        elseif level == lastLevel then
            -- XP may reset before UnitLevel reflects the new level. Keep the old
            -- baseline until the deferred level-up sample sees a coherent state.
            if xp < lastXP then return end
            gained = xp - lastXP
            ns.Database.AddData("session", "xpThisLevel", gained)
        end
        if gained > 0 then
            ns.Database.AddData("totals", "xp", gained)
            ns.Database.AddData("session", "xp", gained)
        end
    end
    lastXP, lastXPMax, lastLevel = xp, maximum, level
    if changed then ns:FireCallback("TRACKING_CHANGED") end
end

local function deferredXP()
    xpQueued = false
    Tracking.TrackXP()
end
function Tracking.QueueXP()
    if xpQueued then return end
    xpQueued = true
    C_Timer.After(0, deferredXP)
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

ns:RegisterCallback("SETTINGS_CHANGED", function(key)
    if key == "enableGoldTracking" then
        Tracking.SetMoneyBaseline()
        Tracking.SetItemBaselines()
    end
    if key == "enableXPTracking" then Tracking.SetXPBaseline() end
end)
