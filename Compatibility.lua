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
    if type(UnitXP) == "function" then
        local ok, value = pcall(UnitXP, "player")
        if ok then
            return tonumber(value) or 0
        end
    end
    for _, getterName in ipairs({ "GetXP", "GetPlayerXP" }) do
        local getter = _G[getterName]
        if type(getter) == "function" then
            local ok, value = pcall(getter)
            if ok then
                return tonumber(value) or 0
            end
        end
    end
    return 0
end

function API.GetUnitXPMax()
    if type(UnitXPMax) == "function" then
        local ok, value = pcall(UnitXPMax, "player")
        if ok then
            return tonumber(value) or 0
        end
    end
    for _, getterName in ipairs({ "GetXPMax", "GetMaxXP", "GetPlayerXPMax" }) do
        local getter = _G[getterName]
        if type(getter) == "function" then
            local ok, value = pcall(getter)
            if ok then
                return tonumber(value) or 0
            end
        end
    end
    return 0
end

function API.GetUnitLevel()
    if type(UnitLevel) == "function" then
        local ok, value = pcall(UnitLevel, "player")
        if ok then
            return tonumber(value) or 0
        end
    end
    for _, getterName in ipairs({ "GetUnitLevel", "GetPlayerLevel", "GetLevel" }) do
        local getter = _G[getterName]
        if type(getter) == "function" then
            local ok, value = pcall(getter, "player")
            if ok then
                return tonumber(value) or 0
            end
        end
    end
    return 0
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

function API.IsMaxLevel()
    local level = API.GetUnitLevel()

    local maxLevel
    if type(GetMaxPlayerLevel) == "function" then
        local ok, value = pcall(GetMaxPlayerLevel)
        if ok then maxLevel = tonumber(value) end
    elseif type(MAX_PLAYER_LEVEL) == "number" then
        maxLevel = tonumber(MAX_PLAYER_LEVEL)
    elseif type(GetMaxLevelForPlayerExpansion) == "function" then
        local ok, value = pcall(GetMaxLevelForPlayerExpansion)
        if ok then maxLevel = tonumber(value) end
    end

    if maxLevel and maxLevel > 0 then
        return level >= maxLevel
    end
    return false
end
