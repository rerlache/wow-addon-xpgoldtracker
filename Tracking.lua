local Addon = XPGoldGained or {}
XPGoldGained = Addon

Addon.Tracking = Addon.Tracking or {}
local Tracking = Addon.Tracking

Tracking.lastMoney = nil
Tracking.lastPlayerXP = nil
Tracking.lastPlayerXPMax = nil
Tracking.lastPlayerLevel = nil

local function getMoney()
    if Addon.API and Addon.API.GetMoney then
        return Addon.API.GetMoney()
    end
    return 0
end

function Tracking.SetMoneyBaseline()
    Tracking.lastMoney = getMoney()
end

function Tracking.SetXPBaseline()
    if Addon.API then
        Tracking.lastPlayerXP = Addon.API.GetUnitXP()
        Tracking.lastPlayerXPMax = Addon.API.GetUnitXPMax()
        Tracking.lastPlayerLevel = Addon.API.GetUnitLevel()
    else
        Tracking.lastPlayerXP = UnitXP and UnitXP("player") or 0
        Tracking.lastPlayerXPMax = UnitXPMax and UnitXPMax("player") or 0
        Tracking.lastPlayerLevel = UnitLevel and UnitLevel("player") or 0
    end
end

function Tracking.TrackMoney()
    local currentMoney = getMoney()

    if Tracking.lastMoney then
        if currentMoney > Tracking.lastMoney then
            local gainedCopper = currentMoney - Tracking.lastMoney
            XPGoldDB.totals.moneyCopper = (XPGoldDB.totals.moneyCopper or 0) + gainedCopper
            XPGoldDB.session.moneyCopper = (XPGoldDB.session.moneyCopper or 0) + gainedCopper
        elseif currentMoney < Tracking.lastMoney then
            local spentCopper = Tracking.lastMoney - currentMoney
            XPGoldDB.totals.moneySpentCopper = (XPGoldDB.totals.moneySpentCopper or 0) + spentCopper
            XPGoldDB.session.moneySpentCopper = (XPGoldDB.session.moneySpentCopper or 0) + spentCopper
        end
    end

    Tracking.lastMoney = currentMoney
end

function Tracking.TrackXP()
    if not Addon.Database.GetSetting("enableXPTracking") then
        Tracking.SetXPBaseline()
        return
    end

    local currentXP = Addon.API and Addon.API.GetUnitXP() or (UnitXP and UnitXP("player") or 0)
    local currentXPMax = Addon.API and Addon.API.GetUnitXPMax() or (UnitXPMax and UnitXPMax("player") or 0)
    local currentLevel = Addon.API and Addon.API.GetUnitLevel() or (UnitLevel and UnitLevel("player") or 0)
    local gainedXP = 0
    local leveledUp = Tracking.lastPlayerLevel and currentLevel > Tracking.lastPlayerLevel or false

    if leveledUp then
        local beforeLevelXP = Tracking.lastPlayerXP and Tracking.lastPlayerXPMax
            and math.max(0, Tracking.lastPlayerXPMax - Tracking.lastPlayerXP)
            or 0
        gainedXP = beforeLevelXP + currentXP
        XPGoldDB.session.xpThisLevel = 0
    elseif Tracking.lastPlayerXP then
        gainedXP = math.max(0, currentXP - Tracking.lastPlayerXP)
    end

    if gainedXP > 0 then
        XPGoldDB.totals.xp = (XPGoldDB.totals.xp or 0) + gainedXP
        XPGoldDB.session.xp = (XPGoldDB.session.xp or 0) + gainedXP
        XPGoldDB.session.xpThisLevel = leveledUp
            and currentXP
            or (XPGoldDB.session.xpThisLevel or 0) + gainedXP
    end

    Tracking.lastPlayerXP = currentXP
    Tracking.lastPlayerXPMax = currentXPMax
    Tracking.lastPlayerLevel = currentLevel
end

function Tracking.TrackKill()
    XPGoldDB.totals.kills = (XPGoldDB.totals.kills or 0) + 1
    XPGoldDB.session.kills = (XPGoldDB.session.kills or 0) + 1
end

function Tracking.ResetSessionBaselines()
    Tracking.SetMoneyBaseline()
    Tracking.SetXPBaseline()
end
