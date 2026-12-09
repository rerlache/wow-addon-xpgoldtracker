local Addon = XPGoldGained

local xpFrame = Addon.UI.CreatePanel("XPGoldGainedXPFrame", 600, 120, nil, false)
xpFrame:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
Addon.UI.RestoreFramePosition("xp", xpFrame)
xpFrame:EnableMouse(true)
xpFrame:SetMovable(true)
xpFrame:RegisterForDrag("LeftButton")
xpFrame:SetClampedToScreen(true)

xpFrame:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)
xpFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    Addon.UI.SaveFramePosition("xp", self)
end)
xpFrame:SetScript("OnShow", function()
    local ok, err = pcall(Addon.UI.RefreshXPFrame)
    if not ok then
        print("XPGoldGained XP refresh error: " .. tostring(err))
    end
end)

xpFrame.levelText = xpFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
xpFrame.levelText:SetPoint("TOP", xpFrame, "TOP", 0, -35)

xpFrame.durationText = xpFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
xpFrame.durationText:SetPoint("TOPLEFT", xpFrame, "TOPLEFT", 15, -35)

xpFrame.etaText = xpFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
xpFrame.etaText:SetPoint("TOPRIGHT", xpFrame, "TOPRIGHT", -15, -35)

xpFrame.xpBar = CreateFrame("Frame", nil, xpFrame)
xpFrame.xpBar:SetSize(390, 30)
xpFrame.xpBar:SetPoint("BOTTOMLEFT", xpFrame, "BOTTOMLEFT", 15, 20)
xpFrame.xpBar.background = xpFrame.xpBar:CreateTexture(nil, "BACKGROUND")
xpFrame.xpBar.background:SetAllPoints()
xpFrame.xpBar.background:SetColorTexture(0.1, 0.1, 0.1, 0.9)
xpFrame.xpBar.fill = xpFrame.xpBar:CreateTexture(nil, "ARTWORK")
xpFrame.xpBar.fill:SetPoint("LEFT", xpFrame.xpBar, "LEFT", 0, 0)
xpFrame.xpBar.fill:SetColorTexture(0.35, 0.55, 1.0, 1)

xpFrame.currentXPText = xpFrame.xpBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
xpFrame.currentXPText:SetPoint("LEFT", xpFrame.xpBar, "LEFT", 6, 0)
xpFrame.remainingXPText = xpFrame.xpBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
xpFrame.remainingXPText:SetPoint("RIGHT", xpFrame.xpBar, "RIGHT", -6, 0)

function Addon.UI.ApplyXPFrameSettings()
    local width = XPGoldDB.settings.xpFrameWidth or 600
    local height = XPGoldDB.settings.xpFrameHeight or 120
    local fontSize = XPGoldDB.settings.xpFontSize or 12

    width = math.max(300, math.min(600, tonumber(width) or 600))
    height = math.max(80, math.min(300, tonumber(height) or 120))
    fontSize = math.max(8, math.min(20, tonumber(fontSize) or 12))

    xpFrame:SetSize(width, height)
    local transparency = XPGoldDB.settings.xpFrameTransparency or 100
    xpFrame:SetBackgroundAlpha((100 - transparency) / 100)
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
    xpFrame.levelText:SetText(tostring(UnitLevel and UnitLevel("player") or 0))
    xpFrame.durationText:SetText("Session Duration: " .. Addon.Formatting.Duration(elapsed))

    local currentXP = UnitXP and UnitXP("player") or 0
    local requiredXP = UnitXPMax and UnitXPMax("player") or 0

    if requiredXP and requiredXP > 0 then
        local xpRemaining = math.max(0, requiredXP - currentXP)
        xpFrame.currentXPText:SetText("Current XP: " .. Addon.Formatting.Number(currentXP))
        xpFrame.remainingXPText:SetText("Remaining XP: " .. Addon.Formatting.Number(xpRemaining))

        local ratio = math.max(0, math.min(1, currentXP / requiredXP))
        xpFrame.xpBar.fill:SetSize(xpFrame.xpBar:GetWidth() * ratio, 30)

        local xpPerHour = elapsed > 0 and (XPGoldDB.session.xp or 0) / elapsed * 3600 or 0
        if xpRemaining == 0 then
            xpFrame.etaText:SetText("Time to Level Up: 00h 00m")
        elseif xpPerHour > 0 then
            xpFrame.etaText:SetText("Time to Level Up: " .. Addon.Formatting.EstimatedDuration(xpRemaining / xpPerHour * 3600))
        else
            xpFrame.etaText:SetText("Time to Level Up: Calculating...")
        end
    else
        xpFrame.xpBar.fill:SetSize(xpFrame.xpBar:GetWidth(), 30)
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
        local ok, err = pcall(Addon.UI.RefreshXPFrame)
        if not ok then
            print("XPGoldGained XP update error: " .. tostring(err))
        end
    end
end)

if Addon.Database.GetSetting("showXPFrame") then
    xpFrame:Show()
else
    xpFrame:Hide()
end

xpFrame:ApplyFrameStyle(XPGoldDB.settings.frameStyle or "Modern")
Addon.UI.XPFrame = xpFrame
Addon.UI.ApplyXPFrameSettings()
Addon.UI.RefreshXPFrame()
