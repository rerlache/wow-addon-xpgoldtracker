local addonName, ns = ...
local Tracking = {}
ns.Tracking = Tracking
local lastMoney, lastXP, lastXPMax, lastLevel
local xpQueued = false

function Tracking.SetMoneyBaseline() lastMoney = ns.API.GetMoney() end

function Tracking.SetXPBaseline()
    lastXP, lastXPMax, lastLevel = ns.API.GetUnitXP(), ns.API.GetUnitXPMax(), ns.API.GetUnitLevel()
end

function Tracking.ResetBaselines()
    Tracking.SetMoneyBaseline()
    Tracking.SetXPBaseline()
end

function Tracking.TrackMoney()
    if not ns.started then return end
    local money = ns.API.GetMoney()
    local previous = lastMoney
    lastMoney = money
    if money and previous and ns.Database.GetSetting("enableGoldTracking") then
        local delta = money - previous
        local key = delta >= 0 and "moneyCopper" or "moneySpentCopper"
        if delta ~= 0 then
            ns.Database.AddData("totals", key, math.abs(delta))
            ns.Database.AddData("session", key, math.abs(delta))
            ns:FireCallback("TRACKING_CHANGED")
        end
    end
    -- Invalid samples break continuity. Never turn an API error into a fake expense.
end

function Tracking.TrackXP()
    if not ns.started then return end
    local xp, maximum, level = ns.API.GetUnitXP(), ns.API.GetUnitXPMax(), ns.API.GetUnitLevel()
    if xp == nil or maximum == nil or level == nil then
        local hadBaseline = lastXP ~= nil
        lastXP, lastXPMax, lastLevel = nil, nil, nil
        if hadBaseline then ns:FireCallback("TRACKING_CHANGED") end
        return
    end
    local gained = 0
    local leveled = lastLevel and level > lastLevel
    local changed = xp ~= lastXP or maximum ~= lastXPMax or level ~= lastLevel
    if ns.Database.GetSetting("enableXPTracking") and lastXP and lastXPMax and lastLevel then
        if leveled then
            gained = math.max(0, lastXPMax - lastXP) + xp
            ns.Database.SetData("session", "xpThisLevel", xp)
            if level > lastLevel + 1 then
                ns.Database.SetData("session", "xpIncomplete", true)
                ns:WarnOnce("XP_INCOMPLETE")
            end
        elseif level == lastLevel then
            -- XP may reset before UnitLevel reflects the new level. Keep the old
            -- baseline until the deferred level-up sample sees a coherent state.
            if xp < lastXP then return end
            gained = xp - lastXP
            ns.Database.AddData("session", "xpThisLevel", gained)
        end
        if gained > 0 then
            ns.Database.AddData("totals", "xp", gained)
            ns.Database.AddData("session", "xp", gained)
        end
    end
    lastXP, lastXPMax, lastLevel = xp, maximum, level
    if changed then ns:FireCallback("TRACKING_CHANGED") end
end

local function deferredXP()
    xpQueued = false
    Tracking.TrackXP()
end
function Tracking.QueueXP()
    if xpQueued then return end
    xpQueued = true
    C_Timer.After(0, deferredXP)
end

function ns:ResetGoldSession()
    if not self.started then
        self:Message("NOT_READY"); return
    end
    -- Settle the previous farm interval into lifetime totals before clearing it.
    Tracking.TrackMoney()
    self.Database.ResetGoldSession()
    Tracking.SetMoneyBaseline()
    self:FireCallback("SESSION_CHANGED")
    self:Message("GOLD_RESET")
end

ns:RegisterCallback("SETTINGS_CHANGED", function(key)
    if key == "enableGoldTracking" then Tracking.SetMoneyBaseline() end
    if key == "enableXPTracking" then Tracking.SetXPBaseline() end
end)
