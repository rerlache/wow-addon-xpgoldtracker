local Addon = XPGoldGained
Addon.Database.Initialize()

SLASH_XGGMAIN1 = "/xgg"
SLASH_XGGSETTINGS1 = "/xgo"
SLASH_XGGSETTINGS2 = "/xggs"
SLASH_XGGXP1 = "/xpxp"
SLASH_XGGXP2 = "/xggxp"
SLASH_XPGOLD1 = "/xpgold"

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

SlashCmdList = SlashCmdList or {}

SlashCmdList["XGGMAIN"] = function(message)
    local command = string.lower(tostring(message or "")):match("^%s*(.-)%s*$")

    if command == "" then
        toggleFrame(Addon.UI and Addon.UI.SettingsFrame)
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
        print("  /xpgold - show or hide the Gold frame")
        print("  /xpgold reset - reset Gold session data")
    else
        print("Unknown /xgg command. Use /xgg ? for help.")
    end
end

SlashCmdList["XGGSETTINGS"] = function()
    toggleFrame(Addon.UI and Addon.UI.SettingsFrame)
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

local function safeRefreshGold()
    if Addon.UI and Addon.UI.RefreshGoldFrame then
        local ok, err = pcall(Addon.UI.RefreshGoldFrame)
        if not ok then
            print("XPGoldGained Gold refresh error: " .. tostring(err))
        end
    end
end

local function safeRefreshXP()
    if Addon.UI and Addon.UI.RefreshXPFrame then
        local ok, err = pcall(Addon.UI.RefreshXPFrame)
        if not ok then
            print("XPGoldGained XP refresh error: " .. tostring(err))
        end
    end
end

Addon.PlayedTime = {}

local lastMoney
local lastPlayerXP
local lastPlayerXPMax
local lastPlayerLevel

local function getMoneySafe()
    if Addon.API and Addon.API.GetMoney then
        return Addon.API.GetMoney()
    end
    return 0
end

local function setMoneyBaseline()
    lastMoney = getMoneySafe()
end

local function setXPBaseline()
    if Addon.API then
        lastPlayerXP = Addon.API.GetUnitXP()
        lastPlayerXPMax = Addon.API.GetUnitXPMax()
        lastPlayerLevel = Addon.API.GetUnitLevel()
        return
    end
    lastPlayerXP = UnitXP and UnitXP("player") or 0
    lastPlayerXPMax = UnitXPMax and UnitXPMax("player") or 0
    lastPlayerLevel = UnitLevel and UnitLevel("player") or 0
end

local function trackMoneyGained()
    local currentMoney = getMoneySafe()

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

    local currentXP = Addon.API and Addon.API.GetUnitXP() or (UnitXP and UnitXP("player") or 0)
    local currentXPMax = Addon.API and Addon.API.GetUnitXPMax() or (UnitXPMax and UnitXPMax("player") or 0)
    local currentLevel = Addon.API and Addon.API.GetUnitLevel() or (UnitLevel and UnitLevel("player") or 0)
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

    safeRefreshGold()

    print("XP and Gold Gained: gold session data reset")
end

function Addon.ResetSession()
    Addon.Database.ResetSession()
    setMoneyBaseline()
    setXPBaseline()

    safeRefreshGold()
    safeRefreshXP()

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
        if Addon.API and Addon.API.RequestPlayedTime then
            Addon.API.RequestPlayedTime()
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
        if Addon.API and Addon.API.RequestPlayedTime then
            Addon.API.RequestPlayedTime()
        end
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local eventType
        local sourceGUID
        if CombatLogGetCurrentEventInfo then
            local ok, _, combatEventType, _, combatSourceGUID = pcall(CombatLogGetCurrentEventInfo)
            if ok then
                eventType = combatEventType
                sourceGUID = combatSourceGUID
            end
        end
        if eventType == "PARTY_KILL"
            and (not UnitGUID or sourceGUID == UnitGUID("player"))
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

    safeRefreshGold()
    safeRefreshXP()
end

eventListenerFrame:SetScript("OnEvent", eventHandler)
for _, eventName in ipairs({
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "COMBAT_LOG_EVENT_UNFILTERED",
    "PLAYER_MONEY",
    "PLAYER_XP_UPDATE",
    "PLAYER_LEVEL_UP",
    "TIME_PLAYED_MSG",
}) do
    if Addon.API and Addon.API.RegisterEvent then
        Addon.API.RegisterEvent(eventListenerFrame, eventName)
    else
        pcall(eventListenerFrame.RegisterEvent, eventListenerFrame, eventName)
    end
end

print("XP and Gold Gained loaded. Use /xgg ? for commands.")