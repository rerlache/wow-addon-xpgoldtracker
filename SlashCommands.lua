local Addon = XPGoldGained or {}
XPGoldGained = Addon

Addon.Commands = {}
local Commands = Addon.Commands

local function toggleFrame(frame, settingKey)
    if not frame then
        print("XPGoldGained: frame is not available yet. Please /reload.")
        return
    end

    if frame:IsShown() then
        frame:Hide()
        if settingKey then
            Addon.Database.SetSetting(settingKey, false)
        end
    else
        frame:Show()
        if settingKey then
            Addon.Database.SetSetting(settingKey, true)
        end
    end
end

local function getSettingsFrame()
    if Addon.UI and Addon.UI.EnsureSettingsFrame then
        return Addon.UI.EnsureSettingsFrame()
    end
    return Addon.UI and Addon.UI.SettingsFrame
end

function Commands.Initialize()
    SLASH_XGGMAIN1 = "/xgg"
    SLASH_XGGXP1 = "/xggxp"
    SLASH_XPGOLD1 = "/xgggold"

    SlashCmdList = SlashCmdList or {}

    SlashCmdList["XGGMAIN"] = function(message)
        local command = string.lower(tostring(message or "")):match("^%s*(.-)%s*$")

        if command == "" then
            -- toggleFrame(getSettingsFrame())
            print("XPGoldGained: Settings window disabled for testing.")
        elseif command == "xp" then
            toggleFrame(Addon.UI and Addon.UI.XPFrame, "showXPFrame")
        elseif command == "gold" then
            toggleFrame(Addon.UI and Addon.UI.GoldFrame, "showGoldFrame")
        elseif command == "?" or command == "help" then
            print("XP and Gold Gained slash commands:")
            print("  /xgg - show or hide the settings frame")
            print("  /xgg xp - show or hide the XP progress frame")
            print("  /xgg gold - show or hide the Gold frame")
            print("  /xgg ? - display this help")
            print("  /xgggold - show or hide the Gold frame")
            print("  /xgggold reset - reset Gold session data")
        else
            print("Unknown /xgg command. Use /xgg ? for help.")
        end
    end

    SlashCmdList["XGGSETTINGS"] = function()
        -- toggleFrame(getSettingsFrame())
        print("XPGoldGained: Settings window disabled for testing.")
    end

    SlashCmdList["XGGXP"] = function()
        toggleFrame(Addon.UI and Addon.UI.XPFrame, "showXPFrame")
    end

    SlashCmdList["XPGOLD"] = function(message)
        local command = string.lower(tostring(message or "")):match("^%s*(.-)%s*$")

        if command == "reset" then
            if Addon.ResetGoldSession then
                Addon.ResetGoldSession()
            end
        else
            toggleFrame(Addon.UI and Addon.UI.GoldFrame, "showGoldFrame")
        end
    end
end

Commands.ToggleFrame = toggleFrame
Commands.Initialize()
