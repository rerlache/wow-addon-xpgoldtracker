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

local settingsFrame = Addon.UI.CreatePanel("XPGoldGainedSettingsFrame", 520, 680, "XP and Gold Gained Settings")
settingsFrame:SetPoint("CENTER")
Addon.UI.RestoreFramePosition("settings", settingsFrame)
settingsFrame:Hide()
settingsFrame:EnableMouse(true)
settingsFrame:SetMovable(true)
settingsFrame:RegisterForDrag("LeftButton")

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

CreateSectionHeader("XP Frame", -220)
Addon.UI.CreateSlider(settingsFrame, "Width", "xpFrameWidth", 300, 600, 10, -260, function()
    if Addon.UI.ApplyXPFrameSettings then
        Addon.UI.ApplyXPFrameSettings()
    end
end)
Addon.UI.CreateSlider(settingsFrame, "Height", "xpFrameHeight", 80, 300, 10, -310, function()
    if Addon.UI.ApplyXPFrameSettings then
        Addon.UI.ApplyXPFrameSettings()
    end
end)
Addon.UI.CreateFontSizeDropdown(settingsFrame, "Font Size", "xpFontSize", -350, function()
    if Addon.UI.ApplyXPFrameSettings then
        Addon.UI.ApplyXPFrameSettings()
    end
end)
Addon.UI.CreateSlider(settingsFrame, "XP Frame Transparency", "xpFrameTransparency", 0, 100, 1, -400, function()
    if Addon.UI.ApplyXPFrameSettings then
        Addon.UI.ApplyXPFrameSettings()
    end
end)

CreateSectionHeader("Gold Frame", -480)
Addon.UI.CreateSlider(settingsFrame, "Width", "goldFrameWidth", 300, 700, 10, -520, function()
    if Addon.UI.ApplyGoldFrameSettings then
        Addon.UI.ApplyGoldFrameSettings()
    end
end)
Addon.UI.CreateSlider(settingsFrame, "Height", "goldFrameHeight", 160, 400, 10, -570, function()
    if Addon.UI.ApplyGoldFrameSettings then
        Addon.UI.ApplyGoldFrameSettings()
    end
end)
Addon.UI.CreateFontSizeDropdown(settingsFrame, "Font Size", "goldFontSize", -620, function()
    if Addon.UI.ApplyGoldFrameSettings then
        Addon.UI.ApplyGoldFrameSettings()
    end
end)
Addon.UI.CreateSlider(settingsFrame, "Gold Frame Transparency", "goldFrameTransparency", 0, 100, 1, -640, function()
    if Addon.UI.ApplyGoldFrameSettings then
        Addon.UI.ApplyGoldFrameSettings()
    end
end)

local settingsCreated = false

local function CreateSettingsCheckboxes()
    if settingsCreated then
        return
    end

    settingsCreated = true
    Addon.Database.Initialize()
    for index, setting in ipairs(settings) do
        Addon.UI.CreateCheckbox(settingsFrame, index - 1, setting)
    end
end

CreateSettingsCheckboxes()

local settingsEventFrame = CreateFrame("Frame", "XPGSettingsEventListener", UIParent)
settingsEventFrame:RegisterEvent("PLAYER_LOGIN")
settingsEventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        CreateSettingsCheckboxes()
    end
end)

local function RegisterGameOptions()
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(settingsFrame, "XP and Gold Gained")
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        settingsFrame.name = "XP and Gold Gained"
        InterfaceOptions_AddCategory(settingsFrame)
    end
end

pcall(RegisterGameOptions)

settingsFrame:ApplyFrameStyle(XPGoldDB.settings.frameStyle or "Modern")

Addon.UI.SettingsFrame = settingsFrame

Addon.UI.CreateStyleDropdown(settingsFrame, -185, function(style)
    if Addon.UI.SettingsFrame then
        Addon.UI.SettingsFrame:ApplyFrameStyle(style)
    end
    if Addon.UI.XPFrame then
        Addon.UI.XPFrame:ApplyFrameStyle(style)
    end
    if Addon.UI.GoldFrame then
        Addon.UI.GoldFrame:ApplyFrameStyle(style)
    end
end)
