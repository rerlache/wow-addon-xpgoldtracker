local Addon = XPGoldGained or {}
XPGoldGained = Addon

Addon.API = {}
local API = Addon

function API.SafeCall(func, ...)
    if type(func) ~= "function" then
        return false
    end
    return pcall(func, ...)
end

function API.RegisterEvent(frame, eventName)
    print("XPGoldGained DEBUG: registering event=" .. tostring(eventName))
    if not frame or type(frame.RegisterEvent) ~= "function" then
        print("XPGoldGained DEBUG: event registration unavailable for=" .. tostring(eventName))
        return false
    end
    local ok = pcall(frame.RegisterEvent, frame, eventName)
    print("XPGoldGained DEBUG: event registration result=" .. tostring(ok) .. " event=" .. tostring(eventName))
    return ok
end

function API.GetMoney()
    if type(GetMoney) ~= "function" then
        return 0
    end
    local ok, value = pcall(GetMoney)
    if not ok then
        return 0
    end
    return tonumber(value) or 0
end

function API.GetUnitXP()
    if type(UnitXP) ~= "function" then
        return 0
    end
    local ok, value = pcall(UnitXP, "player")
    return ok and (tonumber(value) or 0) or 0
end

function API.GetUnitXPMax()
    if type(UnitXPMax) ~= "function" then
        return 0
    end
    local ok, value = pcall(UnitXPMax, "player")
    return ok and (tonumber(value) or 0) or 0
end

function API.GetUnitLevel()
    if type(UnitLevel) ~= "function" then
        return 0
    end
    local ok, value = pcall(UnitLevel, "player")
    return ok and (tonumber(value) or 0) or 0
end

function API.RequestPlayedTime()
    if type(RequestTimePlayed) == "function" then
        return pcall(RequestTimePlayed)
    end
    if type(C_Stats) == "table" and type(C_Stats.RequestTimePlayed) == "function" then
        return pcall(C_Stats.RequestTimePlayed)
    end
    return false
end

function API.GetPlayedTime()
    if type(GetTimePlayed) == "function" then
        local ok, totalTime, levelTime = pcall(GetTimePlayed)
        if ok then
            return tonumber(totalTime) or nil, tonumber(levelTime) or nil
        end
    end
    return nil, nil
end

function API.RegisterOptions(settingsFrame)
    -- Blizzard Options registration is intentionally disabled for Forever.
    -- It can trigger protected-UI restrictions during addon startup.
    return false
end

function API.GetPlayerName()
    if type(UnitName) ~= "function" then
        return "Unknown"
    end
    local ok, name = pcall(UnitName, "player")
    return ok and tostring(name or "Unknown") or "Unknown"
end

function API.GetUnitGUID()
    if type(UnitGUID) ~= "function" then
        return nil
    end
    local ok, guid = pcall(UnitGUID, "player")
    return ok and guid or nil
end

function API.GetCombatLogEvent()
    if type(CombatLogGetCurrentEventInfo) ~= "function" then
        return nil
    end
    local ok, _, eventType, _, sourceGUID = pcall(CombatLogGetCurrentEventInfo)
    if ok then
        return eventType, sourceGUID
    end
    return nil
end
