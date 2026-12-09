local Addon = XPGoldGained

local xpFrame = Addon.UI.CreatePanel("XPGoldGainedXPFrame", 600, 120, nil, false)
xpFrame:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
Addon.UI.ConfigureMovableFrame("xp", xpFrame)
xpFrame:SetClampedToScreen(true)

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

xpFrame.levelText:SetText("0")
xpFrame.durationText:SetText("Session Duration: 00:00:00")
xpFrame.etaText:SetText("Time to Level Up: Calculating...")
xpFrame.currentXPText:SetText("Current XP: 0")
xpFrame.remainingXPText:SetText("Remaining XP: 0")
xpFrame.xpBar.fill:SetSize(0, 30)

function Addon.UI.ApplyXPFrameSettings()
    if not Addon.Database or type(Addon.Database.GetSetting) ~= "function" then
        return
    end

    local width = Addon.Database.GetSetting("xpFrameWidth") or 600
    local height = Addon.Database.GetSetting("xpFrameHeight") or 120
    local fontSize = Addon.Database.GetSetting("xpFontSize") or 12

    width = math.max(300, math.min(600, tonumber(width) or 600))
    height = math.max(80, math.min(300, tonumber(height) or 120))
    fontSize = math.max(8, math.min(20, tonumber(fontSize) or 12))

    xpFrame:SetSize(width, height)
    local transparency = Addon.Database.GetSetting("xpFrameTransparency") or 100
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

    local startedAt = time()
    if Addon.Database and type(Addon.Database.GetData) == "function" then
        startedAt = Addon.Database.GetData("session", "startedAt") or startedAt
    end
    local elapsed = time() - startedAt

    local level = 0
    local currentXP = 0
    local requiredXP = 0

    if Addon.API then
        if type(Addon.API.GetUnitLevel) == "function" then
            level = tonumber(Addon.API.GetUnitLevel()) or 0
        end
        if type(Addon.API.GetUnitXP) == "function" then
            currentXP = tonumber(Addon.API.GetUnitXP()) or 0
        end
        if type(Addon.API.GetUnitXPMax) == "function" then
            requiredXP = tonumber(Addon.API.GetUnitXPMax()) or 0
        end
    end

    xpFrame.levelText:SetText(tostring(tonumber(level) or 0))
    xpFrame.durationText:SetText("Session Duration: " .. Addon.Formatting.Duration(elapsed))

    if requiredXP and requiredXP > 0 then
        local xpRemaining = math.max(0, requiredXP - currentXP)
        xpFrame.currentXPText:SetText("Current XP: " .. Addon.Formatting.Number(currentXP))
        xpFrame.remainingXPText:SetText("Remaining XP: " .. Addon.Formatting.Number(xpRemaining))

        local ratio = math.max(0, math.min(1, currentXP / requiredXP))
        xpFrame.xpBar.fill:SetSize(xpFrame.xpBar:GetWidth() * ratio, 30)

        local sessionXP = 0
        if Addon.Database and type(Addon.Database.GetData) == "function" then
            sessionXP = Addon.Database.GetData("session", "xp") or 0
        end
        local xpPerHour = elapsed > 0 and sessionXP / elapsed * 3600 or 0
        if xpRemaining == 0 then
            xpFrame.etaText:SetText("Time to Level Up: 00h 00m")
        elseif xpPerHour > 0 then
            xpFrame.etaText:SetText("Time to Level Up: " .. Addon.Formatting.EstimatedDuration(xpRemaining / xpPerHour * 3600))
        else
            xpFrame.etaText:SetText("Time to Level Up: Calculating...")
        end
    else
        xpFrame.xpBar.fill:SetSize(0, 30)

        local isMaxLevel = false
        if Addon.API and type(Addon.API.IsMaxLevel) == "function" then
            isMaxLevel = Addon.API.IsMaxLevel()
        end

        if isMaxLevel then
            xpFrame.currentXPText:SetText("Current XP: Max level")
            xpFrame.remainingXPText:SetText("Remaining XP: 0")
            xpFrame.etaText:SetText("Time to Level Up: Max level")
        else
            xpFrame.currentXPText:SetText("Current XP: Unavailable")
            xpFrame.remainingXPText:SetText("Remaining XP: Unavailable")
            xpFrame.etaText:SetText("Time to Level Up: Unavailable")
        end
    end

    Addon.DebugPrint("XP frame level=" .. tostring(level) .. " currentXP=" .. tostring(currentXP) .. " requiredXP=" .. tostring(requiredXP))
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

Addon.UI.ConfigurePersistentVisibility(xpFrame, "showXPFrame")

Addon.UI.XPFrame = xpFrame
Addon.UI.ApplyXPFrameSettings()
Addon.UI.RefreshXPFrame()
