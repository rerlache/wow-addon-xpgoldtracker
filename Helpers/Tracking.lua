local Addon = XPGoldGained or {}
XPGoldGained = Addon

Addon.Tracking = Addon.Tracking or {}
local Tracking = Addon.Tracking

Tracking.lastMoney = nil
Tracking.lastPlayerXP = nil
Tracking.lastPlayerXPMax = nil
Tracking.lastPlayerLevel = nil

local function getMoney()
    if not Addon.API or type(Addon.API.GetMoney) ~= "function" then
        return 0
    end
    local ok, value = pcall(Addon.API.GetMoney)
    return ok and (tonumber(value) or 0) or 0
end

function Tracking.SetMoneyBaseline()
    Tracking.lastMoney = getMoney()
end

function Tracking.SetXPBaseline()
    Tracking.lastPlayerXP = 0
    Tracking.lastPlayerXPMax = 0
    Tracking.lastPlayerLevel = 0

    if not Addon.API then
        return
    end

    if type(Addon.API.GetUnitXP) == "function" then
        local ok, value = pcall(Addon.API.GetUnitXP)
        Tracking.lastPlayerXP = ok and (tonumber(value) or 0) or 0
    end
    if type(Addon.API.GetUnitXPMax) == "function" then
        local ok, value = pcall(Addon.API.GetUnitXPMax)
        Tracking.lastPlayerXPMax = ok and (tonumber(value) or 0) or 0
    end
    if type(Addon.API.GetUnitLevel) == "function" then
        local ok, value = pcall(Addon.API.GetUnitLevel)
        Tracking.lastPlayerLevel = ok and (tonumber(value) or 0) or 0
    end
end

function Tracking.TrackMoney()
    local currentMoney = getMoney()

    if Tracking.lastMoney then
        if currentMoney > Tracking.lastMoney then
            local gainedCopper = currentMoney - Tracking.lastMoney
            if Addon.Database and type(Addon.Database.AddData) == "function" then
                Addon.Database.AddData("totals", "moneyCopper", gainedCopper)
                Addon.Database.AddData("session", "moneyCopper", gainedCopper)
            end
        elseif currentMoney < Tracking.lastMoney then
            local spentCopper = Tracking.lastMoney - currentMoney
            if Addon.Database and type(Addon.Database.AddData) == "function" then
                Addon.Database.AddData("totals", "moneySpentCopper", spentCopper)
                Addon.Database.AddData("session", "moneySpentCopper", spentCopper)
            end
        end
    end

    Tracking.lastMoney = currentMoney
end

function Tracking.TrackXP()
    if not Addon.Database or type(Addon.Database.GetSetting) ~= "function" then
        Tracking.SetXPBaseline()
        return
    end

    if not Addon.Database.GetSetting("enableXPTracking") then
        Tracking.SetXPBaseline()
        return
    end

    local currentXP = 0
    local currentXPMax = 0
    local currentLevel = 0

    if Addon.API then
        if type(Addon.API.GetUnitXP) == "function" then
            local ok, value = pcall(Addon.API.GetUnitXP)
            currentXP = ok and (tonumber(value) or 0) or 0
        end
        if type(Addon.API.GetUnitXPMax) == "function" then
            local ok, value = pcall(Addon.API.GetUnitXPMax)
            currentXPMax = ok and (tonumber(value) or 0) or 0
        end
        if type(Addon.API.GetUnitLevel) == "function" then
            local ok, value = pcall(Addon.API.GetUnitLevel)
            currentLevel = ok and (tonumber(value) or 0) or 0
        end
    end

    local gainedXP = 0
    local leveledUp = Tracking.lastPlayerLevel and currentLevel > Tracking.lastPlayerLevel or false

    if leveledUp then
        local beforeLevelXP = Tracking.lastPlayerXP and Tracking.lastPlayerXPMax
            and math.max(0, Tracking.lastPlayerXPMax - Tracking.lastPlayerXP)
            or 0
        gainedXP = beforeLevelXP + currentXP
        Addon.Database.SetData("session", "xpThisLevel", 0)
    elseif Tracking.lastPlayerXP then
        gainedXP = math.max(0, currentXP - Tracking.lastPlayerXP)
    end

    if gainedXP > 0 and Addon.Database and type(Addon.Database.AddData) == "function" then
        Addon.Database.AddData("totals", "xp", gainedXP)
        Addon.Database.AddData("session", "xp", gainedXP)
        if type(Addon.Database.SetData) == "function" then
            Addon.Database.SetData(
                "session",
                "xpThisLevel",
                leveledUp and currentXP or (Addon.Database.GetData("session", "xpThisLevel") or 0) + gainedXP
            )
        end
    end

    Tracking.lastPlayerXP = currentXP
    Tracking.lastPlayerXPMax = currentXPMax
    Tracking.lastPlayerLevel = currentLevel
end

function Tracking.TrackKill()
    if not Addon.Database or type(Addon.Database.AddData) ~= "function" then
        return
    end
    Addon.Database.AddData("totals", "kills", 1)
    Addon.Database.AddData("session", "kills", 1)
end

function Tracking.ResetSessionBaselines()
    Tracking.SetMoneyBaseline()
    Tracking.SetXPBaseline()
end
