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
pcall(settingsEventFrame.RegisterEvent, settingsEventFrame, "PLAYER_LOGIN")
settingsEventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        CreateSettingsCheckboxes()
    end
end)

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

settingsFrame:ApplyFrameStyle(XPGoldDB.settings.frameStyle or "Modern")

-- Settings are intentionally opened through slash commands only until
-- the custom client exposes a verified AddOn options API.

local settingsRegistered = false

local function RegisterSettingsPanel()
    if settingsRegistered then
        return
    end

    settingsFrame.name = "XP and Gold Gained"

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, settingsFrame, settingsFrame.name)
        if ok and category then
            local registered = pcall(Settings.RegisterAddOnCategory, category)
            if registered then
                settingsRegistered = true
                return
            end
        end
    end

    if InterfaceOptions_AddCategory then
        local ok = pcall(InterfaceOptions_AddCategory, settingsFrame)
        if ok then
            settingsRegistered = true
        end
    end
end

-- Register immediately and again after login because different Forever builds
-- expose their options UI at slightly different startup stages.
RegisterSettingsPanel()
pcall(function()
    local eventFrame = CreateFrame("Frame", nil, UIParent)
    eventFrame:RegisterEvent("ADDON_LOADED")
    eventFrame:RegisterEvent("PLAYER_LOGIN")
    eventFrame:SetScript("OnEvent", function(_, event, addonName)
        if event == "PLAYER_LOGIN" or (event == "ADDON_LOADED" and addonName == "XPGoldGained") then
            RegisterSettingsPanel()
        end
    end)
end)
