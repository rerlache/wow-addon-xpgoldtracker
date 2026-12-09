local Addon = XPGoldGained
Addon.Database.Initialize()

Addon.PlayedTime = {}

local lastMoney
local lastPlayerXP
local lastPlayerXPMax
local lastPlayerLevel

local function setMoneyBaseline()
    lastMoney = GetMoney()
end

local function setXPBaseline()
    lastPlayerXP = UnitXP("player")
    lastPlayerXPMax = UnitXPMax("player")
    lastPlayerLevel = UnitLevel("player")
end

local function trackMoneyGained()
    local currentMoney = GetMoney()

    if lastMoney then
        if currentMoney > lastMoney then
            local gainedCopper = currentMoney - lastMoney
            XPGoldDB.totals.moneyCopper = (XPGoldDB.totals.moneyCopper or 0) + gainedCopper
            XPGoldDB.session.moneyCopper = (XPGoldDB.session.moneyCopper or 0) + gainedCopper
        elseif currentMoney < lastMoney then
            local spentCopper = lastMoney - currentMoney
            XPGoldDB.totals.moneySpentCopper = (XPGoldDB.totals.moneySpentCopper or 0) + spentCopper
            XPGoldDB.session.moneySpentCopper = (XPGoldDB.session.moneySpentCopper or 0) + spentCopper
        end
    end

    lastMoney = currentMoney
end

local function trackXPGained()
    if not Addon.Database.GetSetting("enableXPTracking") then
        setXPBaseline()
        return
    end

    local currentXP = UnitXP("player")
    local currentXPMax = UnitXPMax("player")
    local currentLevel = UnitLevel("player")
    local gainedXP = 0
    local leveledUp = lastPlayerLevel and currentLevel > lastPlayerLevel or false

    if leveledUp then
        local beforeLevelXP = lastPlayerXP and lastPlayerXPMax
            and math.max(0, lastPlayerXPMax - lastPlayerXP)
            or 0
        gainedXP = beforeLevelXP + currentXP
        XPGoldDB.session.xpThisLevel = 0
    elseif lastPlayerXP then
        gainedXP = math.max(0, currentXP - lastPlayerXP)
    end

    if gainedXP > 0 then
        XPGoldDB.totals.xp = (XPGoldDB.totals.xp or 0) + gainedXP
        XPGoldDB.session.xp = (XPGoldDB.session.xp or 0) + gainedXP
        XPGoldDB.session.xpThisLevel = leveledUp
            and currentXP
            or (XPGoldDB.session.xpThisLevel or 0) + gainedXP
    end

    lastPlayerXP = currentXP
    lastPlayerXPMax = currentXPMax
    lastPlayerLevel = currentLevel
end

function Addon.ResetGoldSession()
    Addon.Database.ResetGoldSession()

    if Addon.UI.RefreshGoldFrame then
        Addon.UI.RefreshGoldFrame()
    end

    print("XP and Gold Gained: gold session data reset")
end

function Addon.ResetSession()
    Addon.Database.ResetSession()
    setMoneyBaseline()
    setXPBaseline()

    if Addon.UI.RefreshGoldFrame then
        Addon.UI.RefreshGoldFrame()
    end
    if Addon.UI.RefreshXPFrame then
        Addon.UI.RefreshXPFrame()
    end

    print("XP and Gold Gained: session data reset")
end

local eventListenerFrame = CreateFrame("Frame", "XGGEventListenerFrame", UIParent)

local function eventHandler(_, event, ...)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local addonName, blockedAction = ...
        print((addonName or "XPGoldGained") .. " blocked action: " .. tostring(blockedAction or "unknown"))
        return
    end

    if event == "TIME_PLAYED_MSG" then
        local totalTime, levelTime = ...
        Addon.PlayedTime.totalBase = tonumber(totalTime) or 0
        Addon.PlayedTime.levelBase = tonumber(levelTime) or 0
        Addon.PlayedTime.receivedAt = time()
    elseif event == "PLAYER_LOGIN" then
        Addon.Database.ResetSession()
        setMoneyBaseline()
        setXPBaseline()
        if RequestTimePlayed then
            RequestTimePlayed()
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        setMoneyBaseline()
        setXPBaseline()
        if XPGoldGainedGoldFrame then
            if Addon.Database.GetSetting("showGoldFrame") then
                XPGoldGainedGoldFrame:Show()
            else
                XPGoldGainedGoldFrame:Hide()
            end
        end
        if XPGoldGainedXPFrame then
            if Addon.Database.GetSetting("showXPFrame") then
                XPGoldGainedXPFrame:Show()
            else
                XPGoldGainedXPFrame:Hide()
            end
        end
    elseif event == "PLAYER_LEVEL_UP" then
        XPGoldDB.session.xpThisLevel = 0
        setXPBaseline()
        if RequestTimePlayed then
            RequestTimePlayed()
        end
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local _, eventType, _, sourceGUID = CombatLogGetCurrentEventInfo()
        if eventType == "PARTY_KILL"
            and sourceGUID == UnitGUID("player")
            and Addon.Database.GetSetting("enableKillTracking")
        then
            XPGoldDB.totals.kills = (XPGoldDB.totals.kills or 0) + 1
            XPGoldDB.session.kills = (XPGoldDB.session.kills or 0) + 1
        end
    elseif event == "PLAYER_MONEY" then
        if Addon.Database.GetSetting("enableGoldTracking") then
            trackMoneyGained()
        else
            setMoneyBaseline()
        end
    elseif event == "PLAYER_XP_UPDATE" then
        trackXPGained()
    end

    if Addon.UI.RefreshGoldFrame then
        Addon.UI.RefreshGoldFrame()
    end
    if Addon.UI.RefreshXPFrame then
        Addon.UI.RefreshXPFrame()
    end
end

eventListenerFrame:SetScript("OnEvent", eventHandler)
eventListenerFrame:RegisterEvent("PLAYER_LOGIN")
eventListenerFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventListenerFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
eventListenerFrame:RegisterEvent("PLAYER_MONEY")
eventListenerFrame:RegisterEvent("PLAYER_XP_UPDATE")
eventListenerFrame:RegisterEvent("PLAYER_LEVEL_UP")
eventListenerFrame:RegisterEvent("TIME_PLAYED_MSG")
eventListenerFrame:RegisterEvent("ADDON_ACTION_BLOCKED")
eventListenerFrame:RegisterEvent("ADDON_ACTION_FORBIDDEN")

SLASH_XGGMAIN1 = "/xgg"
SLASH_XGGSETTINGS1 = "/xgo"
SLASH_XGGSETTINGS2 = "/xggs"
SLASH_XGGXP1 = "/xpxp"
SLASH_XGGXP2 = "/xggxp"
SLASH_XPGOLD1 = "/xpgold"

SlashCmdList["XGGMAIN"] = function(message)
    local command = string.lower(tostring(message or "")):match("^%s*(.-)%s*$")

    if command == "" then
        if Addon.UI.SettingsFrame then
            if Addon.UI.SettingsFrame:IsShown() then
                Addon.UI.SettingsFrame:Hide()
            else
                Addon.UI.SettingsFrame:Show()
            end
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
        print("  /xpgold reset - reset Gold session data")
    else
        print("Unknown /xgg command. Use /xgg ? for help.")
    end
end

SlashCmdList["XGGSETTINGS"] = function()
    if Addon.UI.SettingsFrame then
        if Addon.UI.SettingsFrame:IsShown() then
            Addon.UI.SettingsFrame:Hide()
        else
            Addon.UI.SettingsFrame:Show()
        end
    end
end

SlashCmdList["XGGXP"] = function()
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
end

SlashCmdList["XPGOLD"] = function(message)
    local command = string.lower(tostring(message or "")):match("^%s*(.-)%s*$")
    local goldFrame = Addon.UI.GoldFrame

    if command == "reset" then
        if Addon.ResetGoldSession then
            Addon.ResetGoldSession()
        end
    elseif goldFrame then
        if goldFrame:IsShown() then
            goldFrame:Hide()
            Addon.Database.SetSetting("showGoldFrame", false)
        else
            goldFrame:Show()
            Addon.Database.SetSetting("showGoldFrame", true)
        end
    end
end