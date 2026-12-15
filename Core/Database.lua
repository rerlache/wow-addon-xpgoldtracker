local addonName, ns = ...
local Database = {}
local db = { settings = {}, session = {}, totals = {}, framePositions = {} }
ns.Database = Database
local U, C = ns.Utils, ns.Constants
local ready = false

local function section(data, key)
    if type(data[key]) ~= "table" then data[key] = {} end
    return data[key]
end

-- Each step preserves existing fields (including retired kill counters).
local migrations = {
    [1] = function(data)
        section(data, "totals"); section(data, "session")
        section(data, "settings"); section(data, "framePositions")
    end,
    [2] = function(data)
        for _, name in ipairs({ "totals", "session" }) do
            local values = section(data, name)
            if values.moneySpentCopper == nil then values.moneySpentCopper = 0 end
        end
    end,
    [3] = function(data)
        local session = section(data, "session")
        if session.xpIncomplete == nil then session.xpIncomplete = false end
        local settings = section(data, "settings")
        if settings.hideMinimapButton == nil then settings.hideMinimapButton = false end
        if settings.minimapAngle == nil then settings.minimapAngle = C.Settings.minimapAngle.default end
    end,
}

local function validPosition(position)
    if type(position) ~= "table" or not C.AnchorPoints[position.point] or not C.AnchorPoints[position.relativePoint] then return nil end
    local x, y = U.Number(position.offsetX), U.Number(position.offsetY)
    if not x or not y or math.abs(x) > 10000 or math.abs(y) > 10000 then return nil end
    -- Only restore to UIParent: never anchor addon windows to arbitrary Blizzard frames.
    if position.relativeTo and position.relativeTo ~= "UIParent" then return nil end
    return { point = position.point, relativeTo = "UIParent", relativePoint = position.relativePoint, offsetX = x, offsetY =
    y }
end

function Database.Initialize()
    if ready then return true end
    local data = XPGoldDB
    if data == nil then data = {} end
    if type(data) ~= "table" then
        ns:WarnOnce("DATABASE_ERROR"); return false
    end
    local version = data.schemaVersion == nil and 0 or U.Number(data.schemaVersion)
    if not version or version < 0 or version % 1 ~= 0 or version > C.SchemaVersion then
        ns:WarnOnce("DATABASE_ERROR")
        return false
    end
    -- All supported migrations are additive and idempotent. Stamp only after validation.
    for nextVersion = version + 1, C.SchemaVersion do migrations[nextVersion](data) end
    for _, name in ipairs({ "totals", "session", "settings", "framePositions" }) do section(data, name) end
    for _, name in ipairs({ "totals", "session" }) do
        for _, key in ipairs(C.CounterKeys) do data[name][key] = U.NonNegative(data[name][key], 0) end
    end
    data.session.startedAt = U.NonNegative(data.session.startedAt, time())
    data.session.goldStartedAt = U.NonNegative(data.session.goldStartedAt, data.session.startedAt)
    if data.session.startedAt == 0 or data.session.startedAt > time() then data.session.startedAt = time() end
    if data.session.goldStartedAt == 0 or data.session.goldStartedAt > time() then data.session.goldStartedAt = time() end
    data.session.xpIncomplete = data.session.xpIncomplete == true
    for key in pairs(C.Settings) do data.settings[key] = U.Setting(key, data.settings[key]) end
    for name, position in pairs(data.framePositions) do data.framePositions[name] = validPosition(position) end
    data.schemaVersion = C.SchemaVersion
    db, XPGoldDB, ready = data, data, true
    return true
end

function Database.IsReady() return ready end

function Database.GetSetting(key) return ready and db.settings[key] end

function Database.SetSetting(key, value)
    if not ready or not C.Settings[key] then return false end
    value = U.Setting(key, value)
    if db.settings[key] == value then return false end
    db.settings[key] = value
    ns:FireCallback("SETTINGS_CHANGED", key, value)
    return true
end

function Database.GetData(name, key)
    if not ready or not key or (name ~= "session" and name ~= "totals") then return nil end
    return db[name][key]
end

function Database.SetData(name, key, value)
    if not ready or (name ~= "session" and name ~= "totals") then return end
    if key == "xpIncomplete" then
        db[name][key] = value == true; return
    end
    value = U.NonNegative(value)
    if value then db[name][key] = value end
end

function Database.AddData(name, key, amount)
    amount = U.NonNegative(amount)
    if not ready or not amount or (name ~= "session" and name ~= "totals") then return end
    Database.SetData(name, key, (db[name][key] or 0) + amount)
end

function Database.GetFramePosition(name)
    return ready and U.Copy(db.framePositions[name]) or nil
end

function Database.SetFramePosition(name, position)
    if not ready or (name ~= "gold" and name ~= "xp") then return end
    db.framePositions[name] = validPosition(position)
end

function Database.ResetSession()
    if not ready then return end
    local session = db.session
    session.startedAt, session.goldStartedAt = time(), time()
    session.moneyCopper, session.moneySpentCopper, session.xp, session.xpThisLevel = 0, 0, 0, 0
    session.startingLevel, session.xpIncomplete = ns.API.GetUnitLevel() or 0, false
end

function Database.ResetGoldSession()
    if not ready then return end
    db.session.moneyCopper, db.session.moneySpentCopper, db.session.goldStartedAt = 0, 0, time()
end
