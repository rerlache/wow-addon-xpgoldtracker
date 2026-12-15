local addonName, ns = ...
local UI, U, L = ns.UI, ns.Utils, ns.L
local rows = {
    { name = "character",        label = "CHARACTER_LABEL" },
    { name = "farmDuration",     label = "SESSION_DURATION_LABEL" },
    { name = "sessionCash",      label = "SESSION_CASH_LABEL" },
    { name = "sessionSpent",     label = "SESSION_SPENT_LABEL" },
    { name = "sessionItems",     label = "SESSION_ITEMS_LABEL" },
    { name = "sessionItemValue", label = "SESSION_ITEM_VALUE_LABEL" },
    { name = "sessionTotal",     label = "SESSION_TOTAL_LABEL" },
    { name = "totalCash",        label = "TOTAL_CASH_LABEL" },
    { name = "totalSpent",       label = "TOTAL_SPENT_LABEL" },
    { name = "totalItems",       label = "TOTAL_ITEMS_LABEL" },
    { name = "totalItemValue",   label = "TOTAL_ITEM_VALUE_LABEL" },
    { name = "totalTotal",       label = "GRAND_TOTAL_LABEL" },
}

local function create()
    local frame = UI.Panel("gold")
    for _, row in ipairs(rows) do
        frame[row.name .. "Label"] = UI.Label(frame, L[row.label])
        frame[row.name .. "Value"] = UI.Label(frame)
        frame[row.name .. "Value"]:SetJustifyH("RIGHT")
        frame.labels[#frame.labels + 1] = frame[row.name .. "Label"]
        frame.labels[#frame.labels + 1] = frame[row.name .. "Value"]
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
        local label, value = frame[row.name .. "Label"], frame[row.name .. "Value"]
        label:ClearAllPoints(); value:ClearAllPoints()
        label:SetWidth(labelWidth); value:SetWidth(valueWidth)
        label:SetPoint("TOPLEFT", 12, y)
        value:SetPoint("TOPRIGHT", -12, y)
    end
end

local function render(frame, data)
    frame.characterValue:SetText(L.CHARACTER:format(data.playerName, data.level and tostring(data.level) or L.UNKNOWN))
    frame.sessionCashValue:SetText(U.Currency(data.sessionGold))
    frame.sessionSpentValue:SetText(U.Currency(data.sessionSpent))
    frame.sessionItemsValue:SetText(U.FormatNumber(data.sessionItemsLooted))
    frame.sessionItemValueValue:SetText(U.Currency(data.sessionItemValue))
    frame.sessionTotalValue:SetText(U.Currency(data.sessionGoldTotal))
    frame.totalCashValue:SetText(U.Currency(data.totalGold))
    frame.totalSpentValue:SetText(U.Currency(data.totalSpent))
    frame.totalItemsValue:SetText(U.FormatNumber(data.totalItemsLooted))
    frame.totalItemValueValue:SetText(U.Currency(data.totalItemValue))
    frame.totalTotalValue:SetText(U.Currency(data.totalGoldTotal))
end

local function clocks(frame, data)
    frame.farmDurationValue:SetText(U.Duration(data.goldElapsed))
end

UI:RegisterWindow("gold", create, apply, render, clocks)
