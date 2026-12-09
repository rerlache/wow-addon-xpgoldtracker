local Addon = XPGoldGained
Addon.Database.Initialize()
Addon.PlayedTime = Addon.PlayedTime or {}
Addon.PlayedTime.levelFallbackAt = Addon.PlayedTime.levelFallbackAt or time()

local function requestPlayedTime()
    if Addon.PlayedTime.requestPending or Addon.PlayedTime.receivedAt then
        return
    end

    Addon.PlayedTime.requestPending = true

    if Addon.API and Addon.API.RequestPlayedTime then
        Addon.API.RequestPlayedTime()
    end
end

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

local function eventHandler(event, ...)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local addonName, blockedAction = ...
        print((addonName or "XPGoldGained") .. " blocked action: " .. tostring(blockedAction or "unknown"))
        if debugstack then
            print(debugstack(2, 4, 0))
        end
        return
    end

    if event == "TIME_PLAYED_MSG" then
        local totalTime, levelTime = ...
        Addon.PlayedTime.totalBase = tonumber(totalTime) or 0
        Addon.PlayedTime.levelBase = tonumber(levelTime) or 0
        Addon.PlayedTime.receivedAt = time()
        Addon.PlayedTime.requestPending = false
    elseif event == "PLAYER_LOGIN" then
        Addon.Database.ResetSession()
        Addon.PlayedTime.levelFallbackAt = time()
        setMoneyBaseline()
        setXPBaseline()
        if Addon.UI then
            Addon.UI.ApplyFrameVisibility(Addon.UI.GoldFrame, "showGoldFrame")
            Addon.UI.ApplyFrameVisibility(Addon.UI.XPFrame, "showXPFrame")
        end
        requestPlayedTime()
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not Addon.PlayedTime.levelFallbackAt then
            Addon.PlayedTime.levelFallbackAt = time()
        end
        setMoneyBaseline()
        setXPBaseline()
        if Addon.UI then
            Addon.UI.ApplyFrameVisibility(Addon.UI.GoldFrame, "showGoldFrame")
            Addon.UI.ApplyFrameVisibility(Addon.UI.XPFrame, "showXPFrame")
        end
    elseif event == "PLAYER_LEVEL_UP" then
        Addon.Database.SetData("session", "xpThisLevel", 0)
        Addon.PlayedTime.levelFallbackAt = time()
        setXPBaseline()
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local eventType
        local sourceGUID
        if Addon.API and Addon.API.GetCombatLogEvent then
            eventType, sourceGUID = Addon.API.GetCombatLogEvent()
        end
        if eventType == "PARTY_KILL"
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

for _, eventName in ipairs({
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "COMBAT_LOG_EVENT_UNFILTERED",
    "PLAYER_MONEY",
    "PLAYER_XP_UPDATE",
    "PLAYER_LEVEL_UP",
    "ADDON_ACTION_BLOCKED",
    "ADDON_ACTION_FORBIDDEN",
}) do
    if Addon.Events and Addon.Events.Register then
        Addon.Events.Register(eventName, eventHandler)
    end
end

print("XP and Gold Gained loaded. Use /xgg ? for commands.")
print("XPGoldGained DEBUG: core startup complete")