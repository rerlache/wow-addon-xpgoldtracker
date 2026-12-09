local ADDON_NAME = "XPGoldGained"

XPGoldGained = XPGoldGained or {}

local Addon = XPGoldGained
local DATABASE_VERSION = 2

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

local function nonNegativeNumber(value)
    local number = tonumber(value)
    if number and number >= 0 then
        return number
    end
    return 0
end

local function getStartingLevel()
    if XPGoldGained.API
        and type(XPGoldGained.API.GetUnitLevel) == "function"
    then
        local ok, level = pcall(XPGoldGained.API.GetUnitLevel)
        if ok then
            return tonumber(level) or 0
        end
    end
    return 0
end

local function initializeDatabase()
    XPGoldDB = XPGoldDB or {}
    XPGoldDB.schemaVersion = DATABASE_VERSION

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
            startingLevel = getStartingLevel(),
        },
        settings = {
            enableKillTracking = true,
            enableGoldTracking = true,
            enableXPTracking = true,
            showXPFrame = true,
            showGoldFrame = true,
            enableDebugLogging = false,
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

    for _, sectionName in ipairs({ "totals", "session", "settings", "framePositions" }) do
        if type(XPGoldDB[sectionName]) ~= "table" then
            XPGoldDB[sectionName] = {}
        end
    end

    XPGoldDB.totals.kills = nonNegativeNumber(XPGoldDB.totals.kills)
    XPGoldDB.totals.moneyCopper = nonNegativeNumber(XPGoldDB.totals.moneyCopper)
    XPGoldDB.totals.moneySpentCopper = nonNegativeNumber(XPGoldDB.totals.moneySpentCopper)
    XPGoldDB.totals.xp = nonNegativeNumber(XPGoldDB.totals.xp)

    XPGoldDB.session.startedAt = nonNegativeNumber(XPGoldDB.session.startedAt)
    if XPGoldDB.session.startedAt == 0 then
        XPGoldDB.session.startedAt = time()
    end
    XPGoldDB.session.goldStartedAt = nonNegativeNumber(XPGoldDB.session.goldStartedAt)
    if XPGoldDB.session.goldStartedAt == 0 then
        XPGoldDB.session.goldStartedAt = time()
    end
    XPGoldDB.session.kills = nonNegativeNumber(XPGoldDB.session.kills)
    XPGoldDB.session.moneyCopper = nonNegativeNumber(XPGoldDB.session.moneyCopper)
    XPGoldDB.session.moneySpentCopper = nonNegativeNumber(XPGoldDB.session.moneySpentCopper)
    XPGoldDB.session.xp = nonNegativeNumber(XPGoldDB.session.xp)
    XPGoldDB.session.xpThisLevel = nonNegativeNumber(XPGoldDB.session.xpThisLevel)
    XPGoldDB.session.startingLevel = nonNegativeNumber(XPGoldDB.session.startingLevel)
    if XPGoldDB.session.startingLevel == 0 then
        XPGoldDB.session.startingLevel = getStartingLevel()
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
    if type(XPGoldDB.settings.enableDebugLogging) ~= "boolean" then
        XPGoldDB.settings.enableDebugLogging = false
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
        startingLevel = getStartingLevel(),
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
