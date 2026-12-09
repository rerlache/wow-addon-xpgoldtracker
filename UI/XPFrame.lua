local Addon = XPGoldGained

local xpFrame = CreateFrame("Frame", "XPGoldGainedXPFrame", UIParent, "BasicFrameTemplateWithInset")
xpFrame:SetSize(420, 120)
xpFrame:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
Addon.UI.RestoreFramePosition("xp", xpFrame)
xpFrame:EnableMouse(true)
xpFrame:SetMovable(true)
xpFrame:RegisterForDrag("LeftButton")
table.insert(UISpecialFrames, "XPGoldGainedXPFrame")

xpFrame.TitleBg:SetHeight(30)
xpFrame.title = xpFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
xpFrame.title:SetPoint("TOPLEFT", xpFrame.TitleBg, "TOPLEFT", 5, -3)
xpFrame.title:SetText("XP Progress")

xpFrame.levelText = xpFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
xpFrame.levelText:SetPoint("TOP", xpFrame, "TOP", 0, -35)

xpFrame:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)
xpFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    Addon.UI.SaveFramePosition("xp", self)
end)
xpFrame:SetScript("OnShow", function()
    Addon.UI.RefreshXPFrame()
end)

xpFrame.durationText = xpFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
xpFrame.durationText:SetPoint("TOPLEFT", xpFrame, "TOPLEFT", 15, -35)

xpFrame.etaText = xpFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
xpFrame.etaText:SetPoint("TOPRIGHT", xpFrame, "TOPRIGHT", -15, -35)

xpFrame.xpBar = CreateFrame("StatusBar", nil, xpFrame)
xpFrame.xpBar:SetSize(390, 30)
xpFrame.xpBar:SetPoint("BOTTOMLEFT", xpFrame, "BOTTOMLEFT", 15, 20)
xpFrame.xpBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
xpFrame.xpBar:SetStatusBarColor(0.35, 0.55, 1.0)
xpFrame.xpBar.background = xpFrame.xpBar:CreateTexture(nil, "BACKGROUND")
xpFrame.xpBar.background:SetAllPoints()
xpFrame.xpBar.background:SetColorTexture(0.1, 0.1, 0.1, 0.9)
xpFrame.xpBar:SetMinMaxValues(0, 1)
xpFrame.xpBar:SetValue(0)

xpFrame.currentXPText = xpFrame.xpBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
xpFrame.currentXPText:SetPoint("LEFT", xpFrame.xpBar, "LEFT", 6, 0)
xpFrame.remainingXPText = xpFrame.xpBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
xpFrame.remainingXPText:SetPoint("RIGHT", xpFrame.xpBar, "RIGHT", -6, 0)

function Addon.UI.ApplyXPFrameSettings()
    local width = XPGoldDB.settings.xpFrameWidth or 420
    local height = XPGoldDB.settings.xpFrameHeight or 120
    local fontSize = XPGoldDB.settings.xpFontSize or 12

    width = math.max(300, math.min(600, tonumber(width) or 420))
    height = math.max(80, math.min(300, tonumber(height) or 120))
    fontSize = math.max(8, math.min(20, tonumber(fontSize) or 12))

    xpFrame:SetSize(width, height)
    xpFrame.xpBar:SetSize(width - 30, 30)
    Addon.UI.ApplyFontSize(xpFrame, fontSize)
    Addon.UI.ApplyFontSize(xpFrame.xpBar, fontSize)

    if xpFrame.levelText then
        local fontPath, _, fontFlags = xpFrame.levelText:GetFont()
        if fontPath then
            xpFrame.levelText:SetFont(fontPath, fontSize + 4, fontFlags)
        end
    end

    if Addon.UI.RefreshXPFrame then
        Addon.UI.RefreshXPFrame()
    end
end

function Addon.UI.RefreshXPFrame()
    if not xpFrame or not xpFrame:IsShown() then
        return
    end

    local elapsed = time() - (XPGoldDB.session.startedAt or time())
    xpFrame.levelText:SetText(tostring(UnitLevel("player")))
    xpFrame.durationText:SetText("Session Duration: " .. Addon.Formatting.Duration(elapsed))

    local currentXP = UnitXP("player")
    local requiredXP = UnitXPMax("player")

    if requiredXP and requiredXP > 0 then
        xpFrame.xpBar:SetMinMaxValues(0, requiredXP)
        xpFrame.xpBar:SetValue(math.max(0, currentXP))

        local xpRemaining = math.max(0, requiredXP - currentXP)
        xpFrame.currentXPText:SetText("Current XP: " .. Addon.Formatting.Number(currentXP))
        xpFrame.remainingXPText:SetText("Remaining XP: " .. Addon.Formatting.Number(xpRemaining))

        local xpPerHour = elapsed > 0 and (XPGoldDB.session.xp or 0) / elapsed * 3600 or 0
        if xpRemaining == 0 then
            xpFrame.etaText:SetText("Time to Level Up: 00h 00m")
        elseif xpPerHour > 0 then
            xpFrame.etaText:SetText("Time to Level Up: " .. Addon.Formatting.EstimatedDuration(xpRemaining / xpPerHour * 3600))
        else
            xpFrame.etaText:SetText("Time to Level Up: Calculating...")
        end
    else
        xpFrame.xpBar:SetMinMaxValues(0, 1)
        xpFrame.xpBar:SetValue(1)
        xpFrame.currentXPText:SetText("Current XP: Max level")
        xpFrame.remainingXPText:SetText("Remaining XP: 0")
        xpFrame.etaText:SetText("Time to Level Up: Max level")
    end
end

local xpUpdateElapsed = 0
xpFrame:SetScript("OnUpdate", function(_, elapsed)
    xpUpdateElapsed = xpUpdateElapsed + elapsed
    if xpUpdateElapsed >= 1 then
        xpUpdateElapsed = 0
        Addon.UI.RefreshXPFrame()
    end
end)

SLASH_XGGXP1 = "/xpxp"
SLASH_XGGXP2 = "/xggxp"
SlashCmdList["XGGXP"] = function()
    if xpFrame:IsShown() then
        xpFrame:Hide()
        Addon.Database.SetSetting("showXPFrame", false)
    else
        xpFrame:Show()
        Addon.Database.SetSetting("showXPFrame", true)
    end
end

if Addon.Database.GetSetting("showXPFrame") then
    xpFrame:Show()
else
    xpFrame:Hide()
end

Addon.UI.XPFrame = xpFrame
Addon.UI.ApplyXPFrameSettings()
Addon.UI.RefreshXPFrame()
