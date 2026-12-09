local Addon = XPGoldGained or {}
XPGoldGained = Addon

Addon.API = {}
local API = Addon.API

function API.SafeCall(func, ...)
    if type(func) ~= "function" then
        return false
    end
    return pcall(func, ...)
end

function API.RegisterEvent(frame, eventName)
    if not frame or type(frame.RegisterEvent) ~= "function" then
        return false
    end
    local ok = pcall(frame.RegisterEvent, frame, eventName)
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
    return false
end

function API.RegisterOptions(settingsFrame)
    if not settingsFrame then
        return false
    end

    settingsFrame.name = "XP and Gold Gained"

    if Settings and type(Settings.RegisterCanvasLayoutCategory) == "function" and type(Settings.RegisterAddOnCategory) == "function" then
        local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, settingsFrame, settingsFrame.name)
        if ok and category then
            local registered = pcall(Settings.RegisterAddOnCategory, category)
            if registered then
                return true
            end
        end
    end

    if type(InterfaceOptions_AddCategory) == "function" then
        local ok = pcall(InterfaceOptions_AddCategory, settingsFrame)
        if ok then
            return true
        end
    end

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
