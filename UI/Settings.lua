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
    },
    {
        settingText = "Enable debug logging",
        settingsKey = "enableDebugLogging",
        settingTooltip = "While enabled, XP and Gold Gained prints debug information to chat."
    }
}

local settingsFrame = nil
local settingsCreated = false

local function CreateFallbackSettingsFrame()
    local fallback = Addon.UI.CreateClassicBox("XPGoldGainedSettingsFallback", 520, 220)
    fallback:SetPoint("CENTER")
    fallback:EnableMouse(true)
    fallback:SetMovable(true)
    fallback:RegisterForDrag("LeftButton")
    fallback:SetScript("OnDragStart", fallback.StartMoving)
    fallback:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if Addon.UI.SaveFramePosition then
            Addon.UI.SaveFramePosition("settings", self)
        end
    end)

    fallback.title = fallback:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fallback.title:SetPoint("TOP", 0, -18)
    fallback.title:SetText("XP and Gold Gained Settings")

    fallback.message = fallback:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fallback.message:SetPoint("CENTER", 0, 10)
    fallback.message:SetText("Custom settings controls unavailable.\nUse /xgg xp or /xgg gold.")

    fallback.close = CreateFrame("Button", nil, fallback)
    fallback.close:SetSize(24, 24)
    fallback.close:SetPoint("TOPRIGHT", -6, -6)
    fallback.close:SetText("X")
    fallback.close:SetScript("OnClick", function()
        fallback:Hide()
    end)

    if fallback.SetBackdropColor then
        pcall(fallback.SetBackdropColor, fallback, 0.08, 0.08, 0.10, 0.96)
    end

    fallback:Hide()
    return fallback
end

local function BuildSettingsFrame()
    if settingsCreated then
        return settingsFrame
    end

    settingsCreated = true
    local ok, err = pcall(function()
        local created
        created, settingsFrame = pcall(CreateFrame, "Frame", "XPGoldGainedSettingsFrame", UIParent, "PortraitFrameTemplate")
        if not created or not settingsFrame then
            settingsFrame = CreateFrame("Frame", "XPGoldGainedSettingsFrame", UIParent)
        end

        settingsFrame:SetSize(400, 450)
        settingsFrame:SetPoint("CENTER")
        settingsFrame:Hide()

        if settingsFrame.SetTitle then
            pcall(settingsFrame.SetTitle, settingsFrame, "XP and Gold Gained")
        end
        if settingsFrame.SetPortraitToAsset then
            pcall(settingsFrame.SetPortraitToAsset, settingsFrame, "Interface\\Icons\\INV_Misc_Gear_01")
        end

        settingsFrame:SetMovable(true)
        settingsFrame:EnableMouse(true)
        settingsFrame:RegisterForDrag("LeftButton")
        settingsFrame:SetScript("OnDragStart", settingsFrame.StartMoving)
        settingsFrame:SetScript("OnDragStop", settingsFrame.StopMovingOrSizing)

        local function CreateSectionHeader(text, yOffset)
            local header = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            header:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 15, yOffset)
            header:SetText(text)
        end

        CreateSectionHeader("XP Frame", -220)
        Addon.UI.CreateSlider(settingsFrame, "Width", "xpFrameWidth", 300, 600, 10, -260, Addon.UI.ApplyXPFrameSettings)
        Addon.UI.CreateSlider(settingsFrame, "Height", "xpFrameHeight", 80, 300, 10, -310, Addon.UI.ApplyXPFrameSettings)
        Addon.UI.CreateFontSizeDropdown(settingsFrame, "Font Size", "xpFontSize", -350, Addon.UI.ApplyXPFrameSettings)
        Addon.UI.CreateSlider(settingsFrame, "XP Frame Transparency", "xpFrameTransparency", 0, 100, 1, -400, Addon.UI.ApplyXPFrameSettings)

        CreateSectionHeader("Gold Frame", -480)
        Addon.UI.CreateSlider(settingsFrame, "Width", "goldFrameWidth", 300, 700, 10, -520, Addon.UI.ApplyGoldFrameSettings)
        Addon.UI.CreateSlider(settingsFrame, "Height", "goldFrameHeight", 160, 400, 10, -570, Addon.UI.ApplyGoldFrameSettings)
        Addon.UI.CreateFontSizeDropdown(settingsFrame, "Font Size", "goldFontSize", -620, Addon.UI.ApplyGoldFrameSettings)
        Addon.UI.CreateSlider(settingsFrame, "Gold Frame Transparency", "goldFrameTransparency", 0, 100, 1, -640, Addon.UI.ApplyGoldFrameSettings)

        for index, setting in ipairs(settings) do
            Addon.UI.CreateCheckbox(settingsFrame, index - 1, setting)
        end
    end)

    if not ok then
        print("XPGoldGained: Settings controls unavailable: " .. tostring(err))
        settingsFrame = CreateFallbackSettingsFrame()
    end

    Addon.UI.SettingsFrame = settingsFrame
    return settingsFrame
end

function Addon.UI.EnsureSettingsFrame()
    return BuildSettingsFrame()
end

-- No Settings UI is created until explicitly requested.
