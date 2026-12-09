local Addon = XPGoldGained
Addon.Database.Initialize()

local function safeRefresh(name, refresh)
    if type(refresh) ~= "function" then
        return
    end
    local ok, err = pcall(refresh)
    if not ok then
        print("XPGoldGained " .. name .. " refresh error: " .. tostring(err))
    end
end

function Addon.RefreshAll()
    if Addon.UI then
        safeRefresh("Gold", Addon.UI.RefreshGoldFrame)
        safeRefresh("XP", Addon.UI.RefreshXPFrame)
    end
end

local function setMoneyBaseline()
    if Addon.Tracking then
        Addon.Tracking.SetMoneyBaseline()
    end
end

local function setXPBaseline()
    if Addon.Tracking then
        Addon.Tracking.SetXPBaseline()
    end
end

function Addon.ResetGoldSession()
    Addon.Database.ResetGoldSession()

    Addon.RefreshAll()

    print("XP and Gold Gained: gold session data reset")
end

function Addon.ResetSession()
    Addon.Database.ResetSession()
    setMoneyBaseline()
    setXPBaseline()

    Addon.RefreshAll()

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
            if Addon.Tracking then Addon.Tracking.TrackKill() end
        end
    elseif event == "PLAYER_MONEY" then
        if Addon.Database.GetSetting("enableGoldTracking") then
            if Addon.Tracking then Addon.Tracking.TrackMoney() end
        else
            setMoneyBaseline()
        end
    elseif event == "PLAYER_XP_UPDATE" then
        if Addon.Tracking then Addon.Tracking.TrackXP() end
    end

    Addon.RefreshAll()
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