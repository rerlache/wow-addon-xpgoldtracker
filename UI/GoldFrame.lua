local Addon = XPGoldGained

local goldFrame = Addon.UI.CreatePanel("XPGoldGainedGoldFrame", 320, 260, nil, false)
goldFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
if not Addon.UI.RestoreFramePosition("gold", goldFrame) then
    Addon.UI.RestoreFramePosition("main", goldFrame)
end

goldFrame:ApplyFrameStyle(XPGoldDB.settings.frameStyle or "Modern")

goldFrame:EnableMouse(true)
goldFrame:SetMovable(true)
goldFrame:RegisterForDrag("LeftButton")
goldFrame:SetClampedToScreen(true)

goldFrame.playerName = goldFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
goldFrame.playerName:SetPoint("TOPLEFT", goldFrame, "TOPLEFT", 15, -35)
local playerName = UnitName and UnitName("player") or "Unknown"
local playerLevel = UnitLevel and UnitLevel("player") or 0
goldFrame.playerName:SetText("Character: " .. playerName .. " (Level " .. playerLevel .. ")")
goldFrame.sessionMoneyGained = Addon.UI.CreateFontString(goldFrame, goldFrame.playerName)
goldFrame.sessionMoneySpent = Addon.UI.CreateFontString(goldFrame, goldFrame.sessionMoneyGained)
goldFrame.lifetimeMoneyGained = Addon.UI.CreateFontString(goldFrame, goldFrame.sessionMoneySpent)
goldFrame.lifetimeMoneySpent = Addon.UI.CreateFontString(goldFrame, goldFrame.lifetimeMoneyGained)
goldFrame.totalPlayed = Addon.UI.CreateFontString(goldFrame, goldFrame.lifetimeMoneySpent)
goldFrame.levelPlayed = Addon.UI.CreateFontString(goldFrame, goldFrame.totalPlayed)
goldFrame.goldPerHour = Addon.UI.CreateFontString(goldFrame, goldFrame.levelPlayed)

function Addon.UI.ApplyGoldFrameSettings()
    local width = XPGoldDB.settings.goldFrameWidth or 320
    local height = XPGoldDB.settings.goldFrameHeight or 260
    local fontSize = XPGoldDB.settings.goldFontSize or 12

    width = math.max(300, math.min(700, tonumber(width) or 320))
    height = math.max(160, math.min(400, tonumber(height) or 260))
    fontSize = math.max(8, math.min(20, tonumber(fontSize) or 12))

    goldFrame:SetSize(width, height)
    local transparency = XPGoldDB.settings.goldFrameTransparency or 100
    goldFrame:SetBackgroundAlpha((100 - transparency) / 100)
    Addon.UI.ApplyFontSize(goldFrame, fontSize)

    if Addon.UI.RefreshGoldFrame then
        Addon.UI.RefreshGoldFrame()
    end
end

function Addon.UI.RefreshGoldFrame()
    if not goldFrame then
        return
    end

    goldFrame.sessionMoneyGained:SetText("Session Gained: " .. Addon.Formatting.Currency(XPGoldDB.session.moneyCopper or 0))
    goldFrame.sessionMoneySpent:SetText("Session Expenses: " .. Addon.Formatting.Currency(XPGoldDB.session.moneySpentCopper or 0))
    goldFrame.lifetimeMoneyGained:SetText("Lifetime Gained: " .. Addon.Formatting.Currency(XPGoldDB.totals.moneyCopper or 0))
    goldFrame.lifetimeMoneySpent:SetText("Lifetime Expenses: " .. Addon.Formatting.Currency(XPGoldDB.totals.moneySpentCopper or 0))

    local played = Addon.PlayedTime
    if played and played.totalBase and played.levelBase and played.receivedAt then
        local sinceRequest = time() - played.receivedAt
        goldFrame.totalPlayed:SetText("Total Game Time: " .. Addon.Formatting.PlayedDuration(played.totalBase + sinceRequest))
        goldFrame.levelPlayed:SetText("Time at Current Level: " .. Addon.Formatting.PlayedDuration(played.levelBase + sinceRequest))
    else
        goldFrame.totalPlayed:SetText("Total Game Time: Loading...")
        goldFrame.levelPlayed:SetText("Time at Current Level: Loading...")
    end
end

goldFrame:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)
goldFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    Addon.UI.SaveFramePosition("gold", self)
end)
goldFrame:SetScript("OnShow", function()
    local ok, err = pcall(Addon.UI.RefreshGoldFrame)
    if not ok then
        print("XPGoldGained Gold refresh error: " .. tostring(err))
    end
end)
goldFrame:SetScript("OnHide", function()
end)

goldFrame.resetButton = CreateFrame("Button", nil, goldFrame)
goldFrame.resetButton:SetSize(100, 24)
goldFrame.resetButton:SetPoint("BOTTOMRIGHT", goldFrame, "BOTTOMRIGHT", -12, 12)
goldFrame.resetButton:SetScript("OnClick", function()
    if Addon.ResetGoldSession then
        Addon.ResetGoldSession()
    end
end)

goldFrame.resetButton.background = goldFrame.resetButton:CreateTexture(nil, "BACKGROUND")
goldFrame.resetButton.background:SetAllPoints()
goldFrame.resetButton.background:SetColorTexture(0.20, 0.20, 0.24, 1)
goldFrame.resetButton.text = goldFrame.resetButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
goldFrame.resetButton.text:SetPoint("CENTER")
goldFrame.resetButton.text:SetText("Reset Gold")

local durationUpdateElapsed = 0
goldFrame:SetScript("OnUpdate", function(_, elapsed)
    durationUpdateElapsed = durationUpdateElapsed + elapsed
    if durationUpdateElapsed >= 1 then
        durationUpdateElapsed = 0
        Addon.UI.RefreshGoldFrame()
    end
end)

Addon.UI.GoldFrame = goldFrame
if Addon.Database.GetSetting("showGoldFrame") then
    goldFrame:Show()
else
    goldFrame:Hide()
end
Addon.UI.ApplyGoldFrameSettings()
Addon.UI.RefreshGoldFrame()
