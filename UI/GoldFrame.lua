local addonName, ns = ...
local UI, U, L = ns.UI, ns.Utils, ns.L
local rows = {
    { name = "character",        label = "CHARACTER_LABEL" },
    { name = "sessionHeader",    label = "GOLD_SESSION_HEADER",     header = true },
    { name = "farmDuration",     label = "SESSION_DURATION_LABEL" },
    { name = "sessionCash",      label = "SESSION_CASH_LABEL" },
    { name = "sessionSpent",     label = "SESSION_SPENT_LABEL" },
    { name = "sessionItemValue", label = "SESSION_ITEM_VALUE_LABEL" },
    { name = "sessionTotal",     label = "SESSION_TOTAL_LABEL",     total = true },
    { name = "sessionRate",      label = "SESSION_RATE_LABEL" },
    { name = "lootHeader",       label = "LOOT_QUALITY_HEADER",     header = true },
    { name = "q0", quality = 0 },
    { name = "q1", quality = 1 },
    { name = "q2", quality = 2 },
    { name = "q3", quality = 3 },
    { name = "q4", quality = 4 },
    { name = "q5", quality = 5 },
    { name = "totalHeader",    label = "GOLD_LIFETIME_HEADER",  header = true },
    { name = "totalCash",      label = "TOTAL_CASH_LABEL" },
    { name = "totalSpent",     label = "TOTAL_SPENT_LABEL" },
    { name = "totalTotal",     label = "GRAND_TOTAL_LABEL",     total = true },
}
local qualityKeys = {
    [0] = "QUALITY_POOR",
    [1] = "QUALITY_COMMON",
    [2] = "QUALITY_UNCOMMON",
    [3] = "QUALITY_RARE",
    [4] = "QUALITY_EPIC",
    [5] = "QUALITY_LEGENDARY",
}
local qualityColors = {
    [0] = "9d9d9d",
    [1] = "ffffff",
    [2] = "1eff00",
    [3] = "0070dd",
    [4] = "a335ee",
    [5] = "ff8000",
}
local sourceLabels = {
    DBMarket = "TSM_MARKET_VALUE",
    DBMinBuyout = "TSM_MIN_BUYOUT",
    Destroy = "TSM_DESTROY",
}

local function qualityText(quality)
    return ("|cff%s%s|r"):format(qualityColors[quality], L[qualityKeys[quality]])
end

local function rowText(row)
    if row.quality ~= nil then return qualityText(row.quality) end
    return L[row.label]
end

local function rowSetting(row)
    return "goldRow_" .. row.name
end

local function isRowSelected(key)
    return ns.Database.GetSetting(key)
end

local function toggleRow(key)
    ns:SetSetting(key, not ns.Database.GetSetting(key))
end

function UI.BuildGoldPriceMenu(menu)
    for quality = 0, 5 do
        local group = menu:CreateButton(qualityText(quality))
        local vendor = group:CreateCheckbox(L.VENDOR_PRICE, function() return true end, function() end)
        vendor:SetEnabled(false)
        local prefix = "goldPrice_q" .. quality .. "_"
        local auction = group:CreateCheckbox(L.AUCTIONATOR_MARKET_VALUE, isRowSelected, toggleRow, prefix .. "Auctionator")
        auction:SetEnabled(quality > 0 and ns.Database.GetSetting("useAuctionator")
            and ns.API.IsAddonInstalled("Auctionator"))
        for _, source in ipairs(ns.Constants.TSMPriceSources) do
            local label = sourceLabels[source] and L[sourceLabels[source]] or source
            local option = group:CreateCheckbox(L.TSM_SOURCE_FORMAT:format(label), isRowSelected, toggleRow, prefix .. source)
            option:SetEnabled(quality > 0 and ns.Database.GetSetting("useTSM")
                and ns.API.IsAddonInstalled("TradeSkillMaster"))
        end
    end
end

function UI.BuildGoldDisplayMenu(menu)
    for _, row in ipairs(rows) do
        if row.header then
            menu:CreateDivider()
            menu:CreateTitle(rowText(row))
        else
            menu:CreateCheckbox(rowText(row), isRowSelected, toggleRow, rowSetting(row))
        end
    end
end

local function create()
    local frame = UI.Panel("gold")
    frame.dividers = {}
    for _, row in ipairs(rows) do
        local label = UI.Label(frame, rowText(row))
        frame[row.name .. "Label"] = label
        frame.labels[#frame.labels + 1] = label
        if row.header then
            label:SetTextColor(1, 0.82, 0.35)
            local divider = frame:CreateTexture(nil, "ARTWORK")
            divider:SetColorTexture(0.75, 0.6, 0.3, 0.45)
            frame.dividers[row.name] = divider
        else
            local value = UI.Label(frame)
            value:SetJustifyH("RIGHT")
            if row.total then value:SetTextColor(1, 0.82, 0.35) end
            frame[row.name .. "Value"] = value
            frame.labels[#frame.labels + 1] = value
        end
    end
    frame.lootHeaderValue = UI.Label(frame)
    frame.lootHeaderValue:SetJustifyH("RIGHT")
    frame.labels[#frame.labels + 1] = frame.lootHeaderValue
    frame.lootToggle = CreateFrame("Button", nil, frame)
    frame.mouseChildren[#frame.mouseChildren + 1] = frame.lootToggle
    frame.lootToggle:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame.lootToggle:RegisterForDrag("LeftButton")
    frame.lootToggle:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
    frame.lootToggle:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
    frame.lootToggle:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "LeftButton" then
            ns:SetSetting("goldItemsExpanded", not ns.Database.GetSetting("goldItemsExpanded"))
        elseif mouseButton == "RightButton" then
            frame:GetScript("OnMouseUp")(frame, mouseButton)
        end
    end)
    frame:SetScript("OnMouseUp", function(self, mouseButton)
        if mouseButton ~= "RightButton" then return end
        if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then
            ns:WarnOnce("CONTEXT_MENU_UNAVAILABLE"); return
        end
        MenuUtil.CreateContextMenu(self, function(_, rootDescription)
            rootDescription:CreateTitle(L.GOLDFARM_MENU)
            local running = ns.Database.IsGoldSessionRunning()
            local start = rootDescription:CreateButton(L.SESSION_START, function() ns:SetGoldSessionRunning(true) end)
            start:SetEnabled(not running and ns.Database.GetSetting("enableGoldTracking"))
            local stop = rootDescription:CreateButton(L.SESSION_STOP, function() ns:SetGoldSessionRunning(false) end)
            stop:SetEnabled(running)
            rootDescription:CreateButton(L.SESSION_CLEAR, function() ns:ResetGoldSession() end)
            rootDescription:CreateDivider()
            rootDescription:CreateTitle(L.SETTINGS_MENU)
            UI.AddLockMenuEntry(rootDescription, "gold")
            UI.BuildGoldDisplayMenu(rootDescription:CreateButton(L.DISPLAY_INFO))
            UI.BuildGoldPriceMenu(rootDescription:CreateButton(L.PRICE_SOURCES))
            rootDescription:CreateDivider()
            rootDescription:CreateButton(L.OPEN_SETTINGS, function() ns.Commands.Route("config") end)
        end)
    end)
    return frame
end

local function apply(frame)
    local size = ns.Database.GetSetting("goldFontSize")
    local rowHeight = size + 8
    local expanded = ns.Database.GetSetting("goldItemsExpanded")
    local visibleCount, group, visibleGroups = 0, nil, {}
    for _, row in ipairs(rows) do
        if row.header then
            group = row.name
        elseif ns.Database.GetSetting(rowSetting(row)) then
            if row.quality == nil or expanded then visibleCount = visibleCount + 1 end
            if group then visibleGroups[group] = true end
        end
    end
    for _ in pairs(visibleGroups) do visibleCount = visibleCount + 1 end
    local width = UI.ApplyPanel(frame, "gold", rowHeight * visibleCount + 24)
    local labelWidth = (width - 24) * 0.56
    local valueWidth = width - 24 - labelWidth
    local index = 0
    for _, row in ipairs(rows) do
        local label = frame[row.name .. "Label"]
        local visible = row.header and visibleGroups[row.name] or
            (not row.header and ns.Database.GetSetting(rowSetting(row)) and (row.quality == nil or expanded))
        label:SetShown(visible)
        local companion = row.header and frame.dividers[row.name] or frame[row.name .. "Value"]
        companion:SetShown(visible and (row.name ~= "lootHeader" or expanded))
        if row.name == "lootHeader" then
            frame.lootToggle:SetShown(visible)
            frame.lootHeaderValue:SetShown(visible and not expanded)
        end
        if visible then
            local y = -10 - index * rowHeight
            index = index + 1
            label:ClearAllPoints(); label:SetPoint("TOPLEFT", 12, y)
            if row.header then
                if row.name == "lootHeader" then
                    label:SetWidth(labelWidth)
                    frame.lootToggle:ClearAllPoints(); frame.lootToggle:SetPoint("TOPLEFT", 12, y)
                    frame.lootToggle:SetSize(labelWidth, rowHeight)
                    frame.lootHeaderValue:ClearAllPoints(); frame.lootHeaderValue:SetPoint("TOPRIGHT", -12, y)
                    frame.lootHeaderValue:SetWidth(valueWidth)
                else
                    label:SetWidth((width - 24) * 0.65)
                end
                companion:ClearAllPoints(); companion:SetPoint("TOPRIGHT", -12, y - size / 2)
                companion:SetSize((width - 24) * 0.3, 1)
            else
                companion:ClearAllPoints()
                label:SetWidth(labelWidth); companion:SetWidth(valueWidth)
                companion:SetPoint("TOPRIGHT", -12, y)
            end
        end
    end
end

local function updateRate(frame, data)
    local rate = data.goldElapsed >= 5 and math.floor(data.sessionGoldTotal / data.goldElapsed * 3600)
    frame.sessionRateValue:SetText(rate and U.Currency(rate) .. "/h" or "-")
end

local function render(frame, data)
    frame.characterValue:SetText(L.CHARACTER:format(data.playerName, data.level and tostring(data.level) or L.UNKNOWN))
    frame.sessionCashValue:SetText(U.Currency(data.sessionGold))
    frame.sessionSpentValue:SetText(U.Currency(data.sessionSpent))
    frame.sessionItemValueValue:SetText(U.Currency(data.sessionItemValue))
    frame.sessionTotalValue:SetText(U.Currency(data.sessionGoldTotal))
    local expanded = ns.Database.GetSetting("goldItemsExpanded")
    local count = data.sessionItemQualityCounts.unknown or 0
    for quality = 0, 7 do
        count = math.min(9007199254740991, count + (data.sessionItemQualityCounts[quality] or 0))
    end
    frame.lootHeaderLabel:SetText(expanded and ("[-] " .. L.LOOT_QUALITY_HEADER)
        or ("[+] %s (%s)"):format(L.LOOT_QUALITY_HEADER, U.FormatNumber(count)))
    frame.lootHeaderValue:SetText(U.Currency(data.sessionItemValue))
    for quality = 0, 5 do
        frame["q" .. quality .. "Label"]:SetText(("%s (%s)"):format(
            qualityText(quality), U.FormatNumber(data.sessionItemQualityCounts[quality] or 0)))
        frame["q" .. quality .. "Value"]:SetText(U.Currency(data.sessionItemQualities[quality] or 0))
    end
    frame.totalCashValue:SetText(U.Currency(data.totalGold))
    frame.totalSpentValue:SetText(U.Currency(data.totalSpent))
    frame.totalTotalValue:SetText(U.Currency(data.totalGoldTotal))
    updateRate(frame, data)
end

local function clocks(frame, data)
    frame.farmDurationValue:SetText(U.Duration(data.goldElapsed))
    updateRate(frame, data)
end

UI:RegisterWindow("gold", create, apply, render, clocks)
