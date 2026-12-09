local Addon = XPGoldGained or {}
XPGoldGained = Addon

Addon.Tracking = Addon.Tracking or {}
local Tracking = Addon.Tracking

Tracking.lastMoney = nil
Tracking.lastPlayerXP = nil
Tracking.lastPlayerXPMax = nil
Tracking.lastPlayerLevel = nil

local function getMoney()
    return Addon.API.GetMoney()
end

function Tracking.SetMoneyBaseline()
    Tracking.lastMoney = getMoney()
end

function Tracking.SetXPBaseline()
    Tracking.lastPlayerXP = Addon.API.GetUnitXP()
    Tracking.lastPlayerXPMax = Addon.API.GetUnitXPMax()
    Tracking.lastPlayerLevel = Addon.API.GetUnitLevel()
end

function Tracking.TrackMoney()
    local currentMoney = getMoney()

    if Tracking.lastMoney then
        if currentMoney > Tracking.lastMoney then
            local gainedCopper = currentMoney - Tracking.lastMoney
            Addon.Database.AddData("totals", "moneyCopper", gainedCopper)
            Addon.Database.AddData("session", "moneyCopper", gainedCopper)
        elseif currentMoney < Tracking.lastMoney then
            local spentCopper = Tracking.lastMoney - currentMoney
            Addon.Database.AddData("totals", "moneySpentCopper", spentCopper)
            Addon.Database.AddData("session", "moneySpentCopper", spentCopper)
        end
    end

    Tracking.lastMoney = currentMoney
end

function Tracking.TrackXP()
    if not Addon.Database.GetSetting("enableXPTracking") then
        Tracking.SetXPBaseline()
        return
    end

    local currentXP = Addon.API.GetUnitXP()
    local currentXPMax = Addon.API.GetUnitXPMax()
    local currentLevel = Addon.API.GetUnitLevel()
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

    if gainedXP > 0 then
        Addon.Database.AddData("totals", "xp", gainedXP)
        Addon.Database.AddData("session", "xp", gainedXP)
        Addon.Database.SetData(
            "session",
            "xpThisLevel",
            leveledUp and currentXP or (Addon.Database.GetData("session", "xpThisLevel") or 0) + gainedXP
        )
    end

    Tracking.lastPlayerXP = currentXP
    Tracking.lastPlayerXPMax = currentXPMax
    Tracking.lastPlayerLevel = currentLevel
end

function Tracking.TrackKill()
    Addon.Database.AddData("totals", "kills", 1)
    Addon.Database.AddData("session", "kills", 1)
end

function Tracking.ResetSessionBaselines()
    Tracking.SetMoneyBaseline()
    Tracking.SetXPBaseline()
end
