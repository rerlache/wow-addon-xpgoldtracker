local Addon = XPGoldGained
Addon.Database.Initialize()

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
    }
}

-- Settings UI implementation moved to UI/Settings.lua.