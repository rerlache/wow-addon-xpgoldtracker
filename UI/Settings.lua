local Addon = XPGoldGained

local settings = {
    {
        settingText = "Enable tracking of Kills",
        settingsKey = "enableKillTracking",
        settingTooltip = "While enabled, your kills will be tracked."
    },
    {
        settingText = "Enable tracking of Gold",
        settingsKey = "enableGoldTracking",
        settingTooltip = "While enabled, your earned and spent money will be tracked."
    },
    {
        settingText = "Enable tracking of XP",
        settingsKey = "enableXPTracking",
        settingTooltip = "While enabled, your earned experience will be tracked."
    },
    {
        settingText = "Show XP Progress Frame",
        settingsKey = "showXPFrame",
        settingTooltip = "While enabled, the separate XP progress frame can be displayed."
    },
    {
        settingText = "Show Gold Frame",
        settingsKey = "showGoldFrame",
        settingTooltip = "While enabled, the Gold statistics frame can be displayed."
    }
}

local settingsFrame = Addon.UI.CreatePanel("XPGoldGainedSettingsFrame", 520, 620, "XP and Gold Gained Settings")
settingsFrame:SetPoint("CENTER")
Addon.UI.RestoreFramePosition("settings", settingsFrame)
settingsFrame:Hide()
settingsFrame:EnableMouse(true)
settingsFrame:SetMovable(true)
settingsFrame:RegisterForDrag("LeftButton")
table.insert(UISpecialFrames, "XPGoldGainedSettingsFrame")

settingsFrame:SetScript("OnDragStart", function(self)
    self:StartMoving()
end)
settingsFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    Addon.UI.SaveFramePosition("settings", self)
end)

local function CreateSectionHeader(text, yOffset)
    local header = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 15, yOffset)
    header:SetText(text)
end

CreateSectionHeader("XP Frame", -180)
Addon.UI.CreateSlider(settingsFrame, "Width", "xpFrameWidth", 300, 600, 10, -220, function()
    if Addon.UI.ApplyXPFrameSettings then
        Addon.UI.ApplyXPFrameSettings()
    end
end)
Addon.UI.CreateSlider(settingsFrame, "Height", "xpFrameHeight", 80, 300, 10, -270, function()
    if Addon.UI.ApplyXPFrameSettings then
        Addon.UI.ApplyXPFrameSettings()
    end
end)
Addon.UI.CreateFontSizeDropdown(settingsFrame, "Font Size", "xpFontSize", -320, function()
    if Addon.UI.ApplyXPFrameSettings then
        Addon.UI.ApplyXPFrameSettings()
    end
end)
Addon.UI.CreateSlider(settingsFrame, "XP Frame Transparency", "xpFrameTransparency", 0, 100, 1, -370, function()
    if Addon.UI.ApplyXPFrameSettings then
        Addon.UI.ApplyXPFrameSettings()
    end
end)

CreateSectionHeader("Gold Frame", -450)
Addon.UI.CreateSlider(settingsFrame, "Width", "goldFrameWidth", 300, 700, 10, -490, function()
    if Addon.UI.ApplyGoldFrameSettings then
        Addon.UI.ApplyGoldFrameSettings()
    end
end)
Addon.UI.CreateSlider(settingsFrame, "Height", "goldFrameHeight", 160, 400, 10, -540, function()
    if Addon.UI.ApplyGoldFrameSettings then
        Addon.UI.ApplyGoldFrameSettings()
    end
end)
Addon.UI.CreateFontSizeDropdown(settingsFrame, "Font Size", "goldFontSize", -590, function()
    if Addon.UI.ApplyGoldFrameSettings then
        Addon.UI.ApplyGoldFrameSettings()
    end
end)
Addon.UI.CreateSlider(settingsFrame, "Gold Frame Transparency", "goldFrameTransparency", 0, 100, 1, -610, function()
    if Addon.UI.ApplyGoldFrameSettings then
        Addon.UI.ApplyGoldFrameSettings()
    end
end)

SLASH_XGGSETTINGS1 = "/xgo"
SLASH_XGGSETTINGS2 = "/xggs"
SLASH_XGGMAIN1 = "/xgg"

SlashCmdList["XGGSETTINGS"] = function()
    if settingsFrame:IsShown() then
        settingsFrame:Hide()
    else
        settingsFrame:Show()
    end
end

local settingsCreated = false
local settingsEventFrame = CreateFrame("Frame", "XPGSettingsEventListener", UIParent)
settingsEventFrame:RegisterEvent("PLAYER_LOGIN")
settingsEventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" and not settingsCreated then
        settingsCreated = true
        Addon.Database.Initialize()
        for index, setting in ipairs(settings) do
            Addon.UI.CreateCheckbox(settingsFrame, index - 1, setting)
        end
    end
end)

SlashCmdList["XGGMAIN"] = function(message)
    local command = string.lower(tostring(message or "")):match("^%s*(.-)%s*$")

    if command == "" then
        if settingsFrame:IsShown() then
            settingsFrame:Hide()
        else
            settingsFrame:Show()
        end
    elseif command == "xp" then
        local xpFrame = Addon.UI.XPFrame
        if xpFrame then
            if xpFrame:IsShown() then
                xpFrame:Hide()
                Addon.Database.SetSetting("showXPFrame", false)
            else
                xpFrame:Show()
                Addon.Database.SetSetting("showXPFrame", true)
            end
        end
    elseif command == "gold" then
        local goldFrame = Addon.UI.GoldFrame
        if goldFrame then
            if goldFrame:IsShown() then
                goldFrame:Hide()
                Addon.Database.SetSetting("showGoldFrame", false)
            else
                goldFrame:Show()
                Addon.Database.SetSetting("showGoldFrame", true)
            end
        end
    elseif command == "?" or command == "help" then
        print("XP and Gold Gained slash commands:")
        print("  /xgg - show or hide the settings frame")
        print("  /xgg xp - show or hide the XP progress frame")
        print("  /xgg gold - show or hide the Gold frame")
        print("  /xgg ? - display this help")
        print("  /xpgold - show or hide the Gold frame")
    else
        print("Unknown /xgg command. Use /xgg ? for help.")
    end
end

Addon.UI.SettingsFrame = settingsFrame
