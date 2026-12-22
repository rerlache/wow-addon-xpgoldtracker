local addonName, ns = ...
local Tracking = {}
ns.Tracking = Tracking
local lastXP, lastXPMax, lastLevel
local xpQueued = false
local mobPatterns, mobSamples, mobLineIDs = {}, {}, {}
local mobSum, mobCount, mobNext = 0, 0, 1
local mobLineNext, mobLevel, mobAvailable = 1, nil, false

local function clearMobSamples(level)
    for i = 1, 10 do mobSamples[i] = nil end
    mobSum, mobCount, mobNext = 0, 0, 1
    mobLevel = level
end

-- Convert Blizzard's positional or sequential printf placeholders to a Lua
-- pattern. Argument 1 is the creature and argument 2 is total XP; all other
-- placeholders describe already-included bonuses, never add them again.
local function compileMobPattern(formatString)
    if type(issecretvalue) == "function" and issecretvalue(formatString) then return nil end
    if type(formatString) ~= "string" or #formatString == 0 then return nil end
    local parts, capture, nextArgument, xpCapture, hasCreature = { "^" }, 0, 1, nil, false
    local index = 1
    while index <= #formatString do
        local c = formatString:sub(index, index)
        if c == "%" then
            local tail = formatString:sub(index)
            if tail:sub(1, 2) == "%%" then
                parts[#parts + 1] = "%%"; index = index + 2
            else
                local position, conversion = tail:match("^%%(%d+)%$([sd])")
                local consumed
                if position then
                    consumed = #position + 3
                    position = tonumber(position)
                else
                    conversion = tail:match("^%%([sd])")
                    if not conversion then return nil end
                    position, consumed = nextArgument, 2
                    nextArgument = nextArgument + 1
                end
                capture = capture + 1
                if capture > 8 then return nil end
                if position == 1 and conversion == "s" then hasCreature = true end
                if position == 2 and conversion == "d" then
                    if xpCapture then return nil end
                    xpCapture = capture
                end
                parts[#parts + 1] = conversion == "d" and "(%d+)" or "(.+)"
                index = index + consumed
            end
        else
            if c:match("[%^%$%(%)%%%.%[%]%*%+%-%?]") then c = "%" .. c end
            parts[#parts + 1] = c
            index = index + 1
        end
    end
    if not hasCreature or not xpCapture then return nil end
    parts[#parts + 1] = "$"
    return { pattern = table.concat(parts), xpCapture = xpCapture }
end

function Tracking.ConfigureMobXP(eventAvailable)
    mobPatterns = {}
    local formats = {
        COMBATLOG_XPGAIN_FIRSTPERSON, COMBATLOG_XPGAIN_FIRSTPERSON_GROUP, COMBATLOG_XPGAIN_FIRSTPERSON_RAID,
        COMBATLOG_XPGAIN_EXHAUSTION1, COMBATLOG_XPGAIN_EXHAUSTION1_GROUP, COMBATLOG_XPGAIN_EXHAUSTION1_RAID,
        COMBATLOG_XPGAIN_EXHAUSTION2, COMBATLOG_XPGAIN_EXHAUSTION2_GROUP, COMBATLOG_XPGAIN_EXHAUSTION2_RAID,
        COMBATLOG_XPGAIN_EXHAUSTION4, COMBATLOG_XPGAIN_EXHAUSTION4_GROUP, COMBATLOG_XPGAIN_EXHAUSTION4_RAID,
        COMBATLOG_XPGAIN_EXHAUSTION5, COMBATLOG_XPGAIN_EXHAUSTION5_GROUP, COMBATLOG_XPGAIN_EXHAUSTION5_RAID,
    }
    -- Some client globals may be absent, so don't use ipairs on this sparse list.
    for index = 1, 15 do
        local compiled = compileMobPattern(formats[index])
        if compiled then mobPatterns[#mobPatterns + 1] = compiled end
    end
    mobAvailable = eventAvailable == true and #mobPatterns > 0
end

function Tracking.GetMobXP()
    return mobAvailable, mobCount, mobSum
end

function Tracking.MobLevelUp(newLevel)
    newLevel = ns.Utils.NonNegative(newLevel)
    if not newLevel or newLevel == 0 then
        local currentLevel = ns.API.GetUnitLevel()
        clearMobSamples(currentLevel and math.max(currentLevel, mobLevel or currentLevel) or mobLevel)
        return
    end
    if newLevel and (not mobLevel or newLevel > mobLevel) then clearMobSamples(newLevel) end
end

function Tracking.TrackMobXP(message, _, _, _, _, _, _, _, _, _, lineID)
    if not ns.started or not mobAvailable or not ns.Database.GetSetting("enableXPTracking") then return end
    if type(issecretvalue) == "function" and issecretvalue(message) then return end
    if type(message) ~= "string" then return end
    local level = ns.API.GetUnitLevel()
    if not level or (mobLevel and level < mobLevel) then return end
    if mobLevel ~= level then clearMobSamples(level) end
    local validLineID = ns.Utils.NonNegative(lineID)
    if validLineID and validLineID > 0 then
        for i = 1, 32 do if mobLineIDs[i] == validLineID then return end end
    end
    for _, entry in ipairs(mobPatterns) do
        local captures = { message:match(entry.pattern) }
        local xp = ns.Utils.NonNegative(captures[entry.xpCapture])
        if xp and xp > 0 then
            if validLineID and validLineID > 0 then
                mobLineIDs[mobLineNext] = validLineID
                mobLineNext = mobLineNext % 32 + 1
            end
            mobSum = mobSum - (mobSamples[mobNext] or 0) + xp
            ns.Zones.Refresh()
            ns.Database.AddData("totals", "kills", 1)
            ns.Database.AddData("session", "kills", 1)
            mobSamples[mobNext] = xp
            mobNext = mobNext % 10 + 1
            mobCount = math.min(10, mobCount + 1)
            ns:FireCallback("TRACKING_CHANGED")
            return
        end
    end
end

function Tracking.SetXPBaseline()
    lastXP, lastXPMax, lastLevel = ns.API.GetUnitXP(), ns.API.GetUnitXPMax(), ns.API.GetUnitLevel()
    if lastLevel and mobLevel ~= lastLevel and (not mobLevel or lastLevel > mobLevel) then
        clearMobSamples(lastLevel)
    end
end

function Tracking.TrackXP()
    if not ns.started then return end
    ns.Zones.Refresh()
    local xp, maximum, level = ns.API.GetUnitXP(), ns.API.GetUnitXPMax(), ns.API.GetUnitLevel()
    if xp == nil or maximum == nil or level == nil then
        local hadBaseline = lastXP ~= nil
        lastXP, lastXPMax, lastLevel = nil, nil, nil
        if hadBaseline then ns:FireCallback("TRACKING_CHANGED") end
        return
    end
    local gained = 0
    if not mobLevel or level > mobLevel then clearMobSamples(level) end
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
    ns.Database.UpdateCharacter(ns.API.GetCharacter())
end
function Tracking.QueueXP()
    if xpQueued then return end
    xpQueued = true
    C_Timer.After(0, deferredXP)
end


ns:RegisterCallback("SETTINGS_CHANGED", function(key)
    if key == "enableXPTracking" then
        clearMobSamples(ns.API.GetUnitLevel())
        Tracking.SetXPBaseline()
    end
end)
