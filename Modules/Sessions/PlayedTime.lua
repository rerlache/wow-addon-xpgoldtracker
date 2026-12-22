local addonName, ns = ...
local PlayedTime = {}
ns.PlayedTime = PlayedTime
local totalBase, levelBase, receivedAt, levelReceivedAt
local pending, pendingLevel, generation = false, nil, 0
local requestCrossedLevel = false

function PlayedTime.TrackingElapsed(kind, now)
    local db = ns.Database
    local start = db.GetData("session", kind == "xp" and "startedAt" or "goldStartedAt")
    local paused = db.GetData("session", kind .. "PausedSeconds") or 0
    local pausedAt = db.GetData("session", kind .. "PausedAt")
    if pausedAt then paused = paused + math.max(0, now - pausedAt) end
    return math.max(0, now - start - paused)
end

function PlayedTime.Request()
    if pending then return end
    pending = true
    pendingLevel = ns.API.GetUnitLevel()
    requestCrossedLevel = false
    generation = generation + 1
    local requestGeneration = generation
    if not ns.API.RequestPlayedTime() then
        pending = false; return
    end
    C_Timer.After(10, function()
        if requestGeneration == generation then pending = false end
    end)
end

function PlayedTime.Receive(total, level)
    total, level = ns.Utils.NonNegative(total), ns.Utils.NonNegative(level)
    if total == nil or level == nil then
        pending = false; return
    end
    totalBase, receivedAt = total, time()
    -- Ignore level-time answers requested on an older level.
    if not requestCrossedLevel and pendingLevel ~= nil and pendingLevel == ns.API.GetUnitLevel() then
        levelBase, levelReceivedAt = level, time()
        ns.Database.SetPlayed(total, level, pendingLevel, receivedAt)
    else
        ns.Database.SetPlayed(total, nil, nil, receivedAt)
    end
    pending = false
    ns:FireCallback("PLAYED_TIME_CHANGED")
end

function PlayedTime.LevelUp()
    levelBase, levelReceivedAt = 0, time()
    requestCrossedLevel = true
    -- The level clock is now exact. Do not send an overlapping /played request:
    -- TIME_PLAYED_MSG has no request ID and an older reply must not overwrite it.
    ns:FireCallback("PLAYED_TIME_CHANGED")
end

function PlayedTime.Get()
    local now = time()
    local total = totalBase and (totalBase + math.max(0, now - receivedAt)) or nil
    local level = levelBase and (levelBase + math.max(0, now - levelReceivedAt)) or nil
    return total, level
end
