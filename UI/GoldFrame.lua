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
    { name = "sessionRate",      label = "SESSION_RATE_LABEL" },
    { name = "lootHeader",       label = "LOOT_QUALITY_HEADER",     header = true },
    { name = "q0", quality = 0 }, { name = "q1", quality = 1 },
    { name = "q2", quality = 2 }, { name = "q3", quality = 3 },
    { name = "q4", quality = 4 }, { name = "q5", quality = 5 },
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

local function rowText(row)
    if row.quality ~= nil then
        return ("|cff%s%s|r"):format(qualityColors[row.quality], L[qualityKeys[row.quality]])
    end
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
    frame:SetScript("OnMouseUp", function(self, mouseButton)
        if mouseButton ~= "RightButton" then return end
        if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then
            ns:WarnOnce("CONTEXT_MENU_UNAVAILABLE"); return
        end
        MenuUtil.CreateContextMenu(self, function(_, rootDescription)
            rootDescription:CreateButton(L.RESET_GOLD, function() ns:ResetGoldSession() end)
            rootDescription:CreateButton(L.OPEN_SETTINGS, function() ns.Commands.Route("config") end)
            rootDescription:CreateDivider()
            for _, row in ipairs(rows) do
                if row.header then
                    rootDescription:CreateDivider()
                    rootDescription:CreateTitle(rowText(row))
                else
                    rootDescription:CreateCheckbox(rowText(row), isRowSelected, toggleRow, rowSetting(row))
                end
            end
        end)
    end)
    return frame
end

local function apply(frame)
    local size = ns.Database.GetSetting("goldFontSize")
    local rowHeight = size + 8
    local visibleCount, group, visibleGroups = 0, nil, {}
    for _, row in ipairs(rows) do
        if row.header then
            group = row.name
        elseif ns.Database.GetSetting(rowSetting(row)) then
            visibleCount = visibleCount + 1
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
            (not row.header and ns.Database.GetSetting(rowSetting(row)))
        label:SetShown(visible)
        local companion = row.header and frame.dividers[row.name] or frame[row.name .. "Value"]
        companion:SetShown(visible)
        if visible then
            local y = -10 - index * rowHeight
            index = index + 1
            label:ClearAllPoints(); label:SetPoint("TOPLEFT", 12, y)
            if row.header then
                label:SetWidth((width - 24) * 0.65)
                companion:ClearAllPoints()
                companion:SetPoint("TOPRIGHT", -12, y - size / 2)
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
    for quality = 0, 5 do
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
