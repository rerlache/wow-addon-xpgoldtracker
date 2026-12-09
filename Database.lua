local ADDON_NAME = "XPGoldGained"

XPGoldGained = XPGoldGained or {}

local Addon = XPGoldGained
local DATABASE_VERSION = 1

local function copyMissing(target, defaults)
    if type(target) ~= "table" then
        local copied = {}
        for key, value in pairs(defaults) do
            if type(value) == "table" then
                copied[key] = copyMissing(nil, value)
            else
                copied[key] = value
            end
        end
        return copied
    end

    for key, value in pairs(defaults) do
        if target[key] == nil then
            if type(value) == "table" then
                target[key] = copyMissing(nil, value)
            else
                target[key] = value
            end
        elseif type(value) == "table" and type(target[key]) ~= "table" then
            target[key] = copyMissing(nil, value)
        end
    end

    return target
end

local function legacyNumber(value)
    local number = tonumber(value)
    if number and number >= 0 then
        return number
    end
    return 0
end

local function migrateLegacyDatabase(database)
    local legacyKills = legacyNumber(database.kills)
    local legacyGold = legacyNumber(database.gold)
    local legacySilver = legacyNumber(database.silver)
    local legacyCopper = legacyNumber(database.copper)
    local legacyMoneyCopper = (legacyGold * 10000) + (legacySilver * 100) + legacyCopper

    database.totals = database.totals or {}
    database.totals.kills = legacyNumber(database.totals.kills) + legacyKills
    database.totals.moneyCopper = legacyNumber(database.totals.moneyCopper) + legacyMoneyCopper
    database.totals.moneySpentCopper = legacyNumber(database.totals.moneySpentCopper)

    database.session = database.session or {}
    database.session.kills = legacyNumber(database.session.kills) + legacyKills
    database.session.moneyCopper = legacyNumber(database.session.moneyCopper) + legacyMoneyCopper
    database.session.moneySpentCopper = legacyNumber(database.session.moneySpentCopper)

    database.settings = database.settings or {}
    if type(database.settingsKeys) == "table" then
        for key, value in pairs(database.settingsKeys) do
            if type(value) == "boolean" then
                database.settings[key] = value
            end
        end
    end

    database.kills = nil
    database.gold = nil
    database.silver = nil
    database.copper = nil
    database.settingsKeys = nil
end

local function initializeDatabase()
    XPGoldDB = XPGoldDB or {}

    local currentVersion = legacyNumber(XPGoldDB.schemaVersion)
    if currentVersion < DATABASE_VERSION then
        migrateLegacyDatabase(XPGoldDB)
    end

    XPGoldDB = copyMissing(XPGoldDB, {
        schemaVersion = DATABASE_VERSION,
        totals = {
            kills = 0,
            moneyCopper = 0,
            moneySpentCopper = 0,
            xp = 0,
        },
        session = {
            startedAt = time(),
            goldStartedAt = time(),
            kills = 0,
            moneyCopper = 0,
            moneySpentCopper = 0,
            xp = 0,
            xpThisLevel = 0,
            startingLevel = XPGoldGained.API and XPGoldGained.API.GetUnitLevel() or 0,
        },
        settings = {
            enableKillTracking = true,
            enableGoldTracking = true,
            enableXPTracking = true,
            showXPFrame = true,
            showGoldFrame = true,
            xpFrameWidth = 600,
            xpFrameHeight = 120,
            xpFontSize = 12,
            goldFrameWidth = 320,
            goldFrameHeight = 260,
            goldFontSize = 12,
        },
        framePositions = {
            gold = nil,
            main = nil,
            settings = nil,
            xp = nil,
        },
    })

    XPGoldDB.schemaVersion = DATABASE_VERSION

    for _, sectionName in ipairs({ "totals", "session", "settings", "framePositions" }) do
        if type(XPGoldDB[sectionName]) ~= "table" then
            XPGoldDB[sectionName] = {}
        end
    end

    XPGoldDB.totals.kills = legacyNumber(XPGoldDB.totals.kills)
    XPGoldDB.totals.moneyCopper = legacyNumber(XPGoldDB.totals.moneyCopper)
    XPGoldDB.totals.moneySpentCopper = legacyNumber(XPGoldDB.totals.moneySpentCopper)
    XPGoldDB.totals.xp = legacyNumber(XPGoldDB.totals.xp)

    XPGoldDB.session.startedAt = legacyNumber(XPGoldDB.session.startedAt)
    if XPGoldDB.session.startedAt == 0 then
        XPGoldDB.session.startedAt = time()
    end
    XPGoldDB.session.goldStartedAt = legacyNumber(XPGoldDB.session.goldStartedAt)
    if XPGoldDB.session.goldStartedAt == 0 then
        XPGoldDB.session.goldStartedAt = time()
    end
    XPGoldDB.session.kills = legacyNumber(XPGoldDB.session.kills)
    XPGoldDB.session.moneyCopper = legacyNumber(XPGoldDB.session.moneyCopper)
    XPGoldDB.session.moneySpentCopper = legacyNumber(XPGoldDB.session.moneySpentCopper)
    XPGoldDB.session.xp = legacyNumber(XPGoldDB.session.xp)
    XPGoldDB.session.xpThisLevel = legacyNumber(XPGoldDB.session.xpThisLevel)
    XPGoldDB.session.startingLevel = legacyNumber(XPGoldDB.session.startingLevel)
    if XPGoldDB.session.startingLevel == 0 then
        XPGoldDB.session.startingLevel = XPGoldGained.API and XPGoldGained.API.GetUnitLevel() or 0
    end

    if type(XPGoldDB.settings.enableXPTracking) ~= "boolean" then
        XPGoldDB.settings.enableXPTracking = true
    end
    if type(XPGoldDB.settings.showXPFrame) ~= "boolean" then
        XPGoldDB.settings.showXPFrame = true
    end
    if type(XPGoldDB.settings.showGoldFrame) ~= "boolean" then
        XPGoldDB.settings.showGoldFrame = true
    end

    local frameSettingDefaults = {
        xpFrameWidth = 600,
        xpFrameHeight = 120,
        xpFontSize = 12,
        xpFrameTransparency = 100,
        goldFrameWidth = 320,
        goldFrameHeight = 260,
        goldFontSize = 12,
        goldFrameTransparency = 100,
    }

    for key, defaultValue in pairs(frameSettingDefaults) do
        local value = tonumber(XPGoldDB.settings[key])
        if not value then
            XPGoldDB.settings[key] = defaultValue
        else
            XPGoldDB.settings[key] = math.floor(value)
        end

        if key:match("Transparency") then
            XPGoldDB.settings[key] = math.max(0, math.min(100, XPGoldDB.settings[key]))
        end
    end
end

local function getSetting(key)
    initializeDatabase()
    return XPGoldDB.settings[key]
end

local function setSetting(key, value)
    initializeDatabase()
    XPGoldDB.settings[key] = value
end

local function resetSession()
    initializeDatabase()
    XPGoldDB.session = {
        startedAt = time(),
        goldStartedAt = time(),
        kills = 0,
        moneyCopper = 0,
        moneySpentCopper = 0,
        xp = 0,
        xpThisLevel = 0,
        startingLevel = XPGoldGained.API and XPGoldGained.API.GetUnitLevel() or 0,
    }
end

local function resetGoldSession()
    initializeDatabase()
    XPGoldDB.session.moneyCopper = 0
    XPGoldDB.session.moneySpentCopper = 0
    XPGoldDB.session.goldStartedAt = time()
end

local function getData(sectionName, key)
    initializeDatabase()
    local section = XPGoldDB[sectionName]
    if type(section) ~= "table" then
        return nil
    end
    return key and section[key] or section
end

local function setData(sectionName, key, value)
    initializeDatabase()
    if type(XPGoldDB[sectionName]) ~= "table" then
        XPGoldDB[sectionName] = {}
    end
    XPGoldDB[sectionName][key] = value
end

local function addData(sectionName, key, amount)
    initializeDatabase()
    if type(XPGoldDB[sectionName]) ~= "table" then
        XPGoldDB[sectionName] = {}
    end
    amount = tonumber(amount) or 0
    XPGoldDB[sectionName][key] = (tonumber(XPGoldDB[sectionName][key]) or 0) + amount
end

local function getFramePosition(frameName)
    initializeDatabase()
    XPGoldDB.framePositions = XPGoldDB.framePositions or {}
    return XPGoldDB.framePositions[frameName]
end

local function setFramePosition(frameName, position)
    initializeDatabase()
    XPGoldDB.framePositions = XPGoldDB.framePositions or {}
    XPGoldDB.framePositions[frameName] = position
end

Addon.Database = {
    Version = DATABASE_VERSION,
    Initialize = initializeDatabase,
    GetSetting = getSetting,
    SetSetting = setSetting,
    GetData = getData,
    SetData = setData,
    AddData = addData,
    GetFramePosition = getFramePosition,
    SetFramePosition = setFramePosition,
    ResetSession = resetSession,
    ResetGoldSession = resetGoldSession,
}

if XPGoldGained.Events and XPGoldGained.Events.Register then
    XPGoldGained.Events.Register("ADDON_LOADED", function(_, addonName)
        if addonName == ADDON_NAME then
            initializeDatabase()
        end
    end)
end

initializeDatabase()
