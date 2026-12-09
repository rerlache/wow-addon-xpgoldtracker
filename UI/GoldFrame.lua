local Addon = XPGoldGained

local goldFrame = Addon.UI.CreatePanel("XPGoldGainedGoldFrame", 320, 260, nil, false)
goldFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Addon.UI.ConfigureMovableFrame("gold", goldFrame, "main")

goldFrame.playerName = goldFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
goldFrame.playerName:SetPoint("TOPLEFT", goldFrame, "TOPLEFT", 15, -35)
local playerName = "Unknown"
local playerLevel = 0

if Addon.API then
    if type(Addon.API.GetPlayerName) == "function" then
        playerName = Addon.API.GetPlayerName()
    end
    if type(Addon.API.GetUnitLevel) == "function" then
        playerLevel = Addon.API.GetUnitLevel()
    end
end

goldFrame.playerName:SetText("Character: " .. playerName .. " (Level " .. playerLevel .. ")")
goldFrame.sessionMoneyGained = Addon.UI.CreateFontString(goldFrame, goldFrame.playerName)
goldFrame.sessionMoneySpent = Addon.UI.CreateFontString(goldFrame, goldFrame.sessionMoneyGained)
goldFrame.lifetimeMoneyGained = Addon.UI.CreateFontString(goldFrame, goldFrame.sessionMoneySpent)
goldFrame.lifetimeMoneySpent = Addon.UI.CreateFontString(goldFrame, goldFrame.lifetimeMoneyGained)
goldFrame.totalPlayed = Addon.UI.CreateFontString(goldFrame, goldFrame.lifetimeMoneySpent)
goldFrame.levelPlayed = Addon.UI.CreateFontString(goldFrame, goldFrame.totalPlayed)

function Addon.UI.ApplyGoldFrameSettings()
    if not Addon.Database or type(Addon.Database.GetSetting) ~= "function" then
        return
    end

    local width = Addon.Database.GetSetting("goldFrameWidth") or 320
    local height = Addon.Database.GetSetting("goldFrameHeight") or 260
    local fontSize = Addon.Database.GetSetting("goldFontSize") or 12

    width = math.max(300, math.min(700, tonumber(width) or 320))
    height = math.max(160, math.min(400, tonumber(height) or 260))
    fontSize = math.max(8, math.min(20, tonumber(fontSize) or 12))

    goldFrame:SetSize(width, height)
    local transparency = Addon.Database.GetSetting("goldFrameTransparency") or 100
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

    if not Addon.Database or type(Addon.Database.GetData) ~= "function" then
        return
    end

    goldFrame.sessionMoneyGained:SetText("Session Gained: " .. Addon.Formatting.Currency(Addon.Database.GetData("session", "moneyCopper") or 0))
    goldFrame.sessionMoneySpent:SetText("Session Expenses: " .. Addon.Formatting.Currency(Addon.Database.GetData("session", "moneySpentCopper") or 0))
    goldFrame.lifetimeMoneyGained:SetText("Lifetime Gained: " .. Addon.Formatting.Currency(Addon.Database.GetData("totals", "moneyCopper") or 0))
    goldFrame.lifetimeMoneySpent:SetText("Lifetime Expenses: " .. Addon.Formatting.Currency(Addon.Database.GetData("totals", "moneySpentCopper") or 0))

    local played = Addon.PlayedTime or {}
    Addon.PlayedTime = played

    if not played.receivedAt
        and Addon.API
        and type(Addon.API.GetPlayedTime) == "function"
    then
        local totalTime, levelTime = Addon.API.GetPlayedTime()
        if totalTime and levelTime then
            played.totalBase = totalTime
            played.levelBase = levelTime
            played.receivedAt = time()
        end
    end

    local now = time()

    if played.totalBase and played.levelBase and played.receivedAt then
        local sinceRequest = now - played.receivedAt
        goldFrame.totalPlayed:SetText("Total Game Time: " .. Addon.Formatting.PlayedDuration(played.totalBase + sinceRequest))
        goldFrame.levelPlayed:SetText("Time at Current Level: " .. Addon.Formatting.PlayedDuration(played.levelBase + sinceRequest))
    else
        local sessionStartedAt = Addon.Database.GetData("session", "startedAt") or now
        goldFrame.totalPlayed:SetText("Total Game Time (session fallback): " .. Addon.Formatting.PlayedDuration(math.max(0, now - sessionStartedAt)))
        local levelStartedAt = played.levelFallbackAt or sessionStartedAt
        goldFrame.levelPlayed:SetText("Time at Current Level: " .. Addon.Formatting.PlayedDuration(math.max(0, now - levelStartedAt)))
    end
end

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
Addon.UI.ConfigurePersistentVisibility(goldFrame, "showGoldFrame")
Addon.UI.ApplyGoldFrameSettings()
Addon.UI.RefreshGoldFrame()
