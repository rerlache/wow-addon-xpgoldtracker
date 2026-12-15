local addonName, ns = ...
local UI, U, L = ns.UI, ns.Utils, ns.L
local rows = {
    { name = "character",        label = "CHARACTER_LABEL" },
    { name = "farmDuration",     label = "SESSION_DURATION_LABEL" },
    { name = "sessionHeader",    label = "GOLD_SESSION_HEADER",     header = true },
    { name = "sessionCash",      label = "SESSION_CASH_LABEL" },
    { name = "sessionSpent",     label = "SESSION_SPENT_LABEL" },
    { name = "sessionItemValue", label = "SESSION_ITEM_VALUE_LABEL" },
    { name = "sessionTotal",     label = "SESSION_TOTAL_LABEL",     total = true },
    { name = "lootHeader",       label = "LOOT_QUALITY_HEADER",     header = true },
    { quality = 0 }, { quality = 2 }, { quality = 4 }, { quality = "other" },
    { name = "totalHeader",    label = "GOLD_LIFETIME_HEADER",  header = true },
    { name = "totalCash",      label = "TOTAL_CASH_LABEL" },
    { name = "totalSpent",     label = "TOTAL_SPENT_LABEL" },
    { name = "totalItemValue", label = "TOTAL_ITEM_VALUE_LABEL" },
    { name = "totalTotal",     label = "GRAND_TOTAL_LABEL",     total = true },
}
local qualityKeys = {
    [0] = "QUALITY_POOR",
    [1] = "QUALITY_COMMON",
    [2] = "QUALITY_UNCOMMON",
    [3] = "QUALITY_RARE",
    [4] = "QUALITY_EPIC",
    [5] = "QUALITY_LEGENDARY",
    other = "QUALITY_OTHER",
    unknown = "QUALITY_UNKNOWN",
}
local qualityColors = {
    [0] = "9d9d9d",
    [1] = "ffffff",
    [2] = "1eff00",
    [3] = "0070dd",
    [4] = "a335ee",
    [5] = "ff8000",
    other = "e6cc80",
    unknown = "b0b0b0",
}

local function pairedQuality(quality)
    if type(quality) == "number" then return quality + 1 end
    if quality == "other" then return "unknown" end
end

local function create()
    local frame = UI.Panel("gold")
    frame.qualityLabels, frame.dividers = {}, {}
    for _, row in ipairs(rows) do
        if row.quality ~= nil then
            local first = row.quality
            local label = UI.Label(frame)
            frame.qualityLabels[first] = label
            frame.labels[#frame.labels + 1] = label
            local secondKey = pairedQuality(first)
            if secondKey then
                local second = UI.Label(frame)
                second:SetJustifyH("RIGHT")
                frame.qualityLabels[secondKey] = second
                frame.labels[#frame.labels + 1] = second
            end
        else
            local label = UI.Label(frame, L[row.label])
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
    end
    frame:SetScript("OnMouseUp", function(self, mouseButton)
        if mouseButton ~= "RightButton" then return end
        if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then
            ns:WarnOnce("CONTEXT_MENU_UNAVAILABLE"); return
        end
        MenuUtil.CreateContextMenu(self, function(_, rootDescription)
            rootDescription:CreateButton(L.RESET_GOLD, function() ns:ResetGoldSession() end)
            rootDescription:CreateButton(L.OPEN_SETTINGS, function() ns.Commands.Route("config") end)
        end)
    end)
    return frame
end

local function apply(frame)
    local size = ns.Database.GetSetting("goldFontSize")
    local rowHeight = size + 8
    local width = UI.ApplyPanel(frame, "gold", rowHeight * #rows + 24)
    local labelWidth = (width - 24) * 0.56
    local valueWidth = width - 24 - labelWidth
    for index, row in ipairs(rows) do
        local y = -10 - (index - 1) * rowHeight
        if row.quality ~= nil then
            local left = frame.qualityLabels[row.quality]
            left:ClearAllPoints(); left:SetWidth((width - 32) / 2); left:SetPoint("TOPLEFT", 12, y)
            local secondKey = pairedQuality(row.quality)
            if secondKey then
                local right = frame.qualityLabels[secondKey]
                right:ClearAllPoints(); right:SetWidth((width - 32) / 2); right:SetPoint("TOPRIGHT", -12, y)
            end
        else
            local label = frame[row.name .. "Label"]
            label:ClearAllPoints(); label:SetPoint("TOPLEFT", 12, y)
            if row.header then
                label:SetWidth((width - 24) * 0.65)
                local divider = frame.dividers[row.name]
                divider:ClearAllPoints()
                divider:SetPoint("TOPRIGHT", -12, y - size / 2)
                divider:SetSize((width - 24) * 0.3, 1)
            else
                local value = frame[row.name .. "Value"]
                value:ClearAllPoints()
                label:SetWidth(labelWidth); value:SetWidth(valueWidth)
                value:SetPoint("TOPRIGHT", -12, y)
            end
        end
    end
end

local function render(frame, data)
    frame.characterValue:SetText(L.CHARACTER:format(data.playerName, data.level and tostring(data.level) or L.UNKNOWN))
    frame.sessionCashValue:SetText(U.Currency(data.sessionGold))
    frame.sessionSpentValue:SetText(U.Currency(data.sessionSpent))
    frame.sessionItemValueValue:SetText(U.Currency(data.sessionItemValue))
    frame.sessionTotalValue:SetText(U.Currency(data.sessionGoldTotal))
    for quality, label in pairs(frame.qualityLabels) do
        local count = quality == "other" and
        math.min(9007199254740991, data.sessionItemQualities[6] + data.sessionItemQualities[7])
            or data.sessionItemQualities[quality]
        label:SetText(("|cff%s%s: %s|r"):format(qualityColors[quality], L[qualityKeys[quality]],
            U.FormatNumber(count or 0)))
    end
    frame.totalCashValue:SetText(U.Currency(data.totalGold))
    frame.totalSpentValue:SetText(U.Currency(data.totalSpent))
    frame.totalItemValueValue:SetText(U.Currency(data.totalItemValue))
    frame.totalTotalValue:SetText(U.Currency(data.totalGoldTotal))
end

local function clocks(frame, data)
    frame.farmDurationValue:SetText(U.Duration(data.goldElapsed))
end

UI:RegisterWindow("gold", create, apply, render, clocks)
