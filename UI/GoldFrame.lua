local addonName, ns = ...
local UI, U, L = ns.UI, ns.Utils, ns.L
local fieldNames = {
    "playerName", "sessionMoneyGained", "sessionMoneySpent", "lifetimeMoneyGained",
    "lifetimeMoneySpent", "farmDuration", "totalPlayed", "levelPlayed",
}

local function create()
    local frame = UI.Panel("gold")
    for _, name in ipairs(fieldNames) do
        frame[name] = UI.Label(frame)
        frame.labels[#frame.labels + 1] = frame[name]
    end
    frame.resetButton = UI.Button(frame, L.RESET_GOLD, 200, function() ns:ResetGoldSession() end)
    frame.resetButton:SetPoint("BOTTOMLEFT", 12, 12)
    return frame
end

local function apply(frame)
    local size = ns.Database.GetSetting("goldFontSize")
    local row = size + 8
    local width = UI.ApplyPanel(frame, "gold", row * #fieldNames + 52)
    for index, name in ipairs(fieldNames) do
        local label = frame[name]
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", 12, -10 - (index - 1) * row)
    end
    frame.playerName:SetWidth(width - 42)
end

local function render(frame, data)
    frame.playerName:SetText(L.CHARACTER:format(data.playerName, data.level and tostring(data.level) or L.UNKNOWN))
    frame.sessionMoneyGained:SetText(L.SESSION_GAINED:format(U.Currency(data.sessionGold)))
    frame.sessionMoneySpent:SetText(L.SESSION_SPENT:format(U.Currency(data.sessionSpent)))
    frame.lifetimeMoneyGained:SetText(L.TOTAL_GAINED:format(U.Currency(data.totalGold)))
    frame.lifetimeMoneySpent:SetText(L.TOTAL_SPENT:format(U.Currency(data.totalSpent)))
end

local function clocks(frame, data)
    frame.farmDuration:SetText(L.FARM_DURATION:format(U.Duration(data.goldElapsed)))
    frame.totalPlayed:SetText(L.TOTAL_PLAYED:format(data.totalPlayed and U.Duration(data.totalPlayed) or L.UNAVAILABLE))
    frame.levelPlayed:SetText(L.LEVEL_PLAYED:format(data.levelPlayed and U.Duration(data.levelPlayed) or L.UNAVAILABLE))
end

UI:RegisterWindow("gold", create, apply, render, clocks)
