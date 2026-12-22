local addonName, ns = ...
local Integration, Adapter = {}, {}
ns.RHToolsIntegration = Integration
local registered = false
local schemaVersion = 1

local function safeString(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    if type(value) ~= "string" or value == "" or #value > 255 then return nil end
    return value
end

local function characterData(character)
    local result = {}
    for _, key in ipairs({ "guid", "name", "firstName", "lastName", "realm", "class", "faction", "race" }) do
        result[key] = safeString(character[key])
    end
    result.level = ns.Utils.NonNegative(character.level)
    return result
end

local function playedData(played)
    if type(played) ~= "table" then return nil end
    local total, received = ns.Utils.NonNegative(played.totalSeconds), ns.Utils.NonNegative(played.receivedAt)
    if not total or not received then return nil end
    local levelSeconds, level = ns.Utils.NonNegative(played.levelSeconds), ns.Utils.NonNegative(played.level)
    if not levelSeconds or not level then levelSeconds, level = nil, nil end
    return { totalSeconds = total, receivedAt = received, levelSeconds = levelSeconds, level = level }
end

function Adapter:GetSchemaVersion()
    return schemaVersion
end

function Adapter:ExportData()
    if not ns.started then return nil, "Tracking not ready" end
    local context, reason = ns.Database.GetExportContext()
    if not context then return nil, reason end
    local db, now = ns.Database, time()
    return {
        schemaVersion = schemaVersion,
        databaseSchemaVersion = ns.Constants.SchemaVersion,
        exportedAt = now,
        source = context.source,
        character = characterData(context.character),
        currentXP = { value = ns.API.GetUnitXP(), maximum = ns.API.GetUnitXPMax() },
        played = playedData(context.played),
        lifetime = {
            xp = db.GetData("totals", "xp"),
            kills = db.GetData("totals", "kills"),
            moneyCopper = db.GetData("totals", "moneyCopper"),
            moneySpentCopper = db.GetData("totals", "moneySpentCopper"),
            itemLootCount = db.GetData("totals", "itemLootCount"),
            itemValueCopper = db.GetData("totals", "itemValueCopper"),
        },
        session = {
            xp = {
                id = context.xpID,
                startedAt = db.GetData("session", "startedAt"),
                elapsedSeconds = ns.PlayedTime.TrackingElapsed("xp", now),
                gained = db.GetData("session", "xp"),
                thisLevel = db.GetData("session", "xpThisLevel"),
                startingLevel = db.GetData("session", "startingLevel"),
                kills = db.GetData("session", "kills"),
                incomplete = db.GetData("session", "xpIncomplete"),
            },
            gold = {
                id = context.goldID,
                startedAt = db.GetData("session", "goldStartedAt"),
                elapsedSeconds = ns.PlayedTime.TrackingElapsed("gold", now),
                moneyCopper = db.GetData("session", "moneyCopper"),
                moneySpentCopper = db.GetData("session", "moneySpentCopper"),
                itemLootCount = db.GetData("session", "itemLootCount"),
                itemValueCopper = db.GetData("session", "itemValueCopper"),
                stopped = not db.IsGoldSessionRunning(),
            },
            endedAt = db.GetData("session", "endedAt"),
        },
    }
end

function Adapter:ValidateImport(data)
    if type(issecretvalue) == "function" and issecretvalue(data) then return false, "Invalid import data" end
    if type(data) ~= "table" then return false, "Invalid import data" end
    local version = data.schemaVersion
    if (type(issecretvalue) == "function" and issecretvalue(version)) or version ~= schemaVersion then
        return false, "Unsupported export schema version"
    end
    return false, "XPGoldTracker is export-only"
end

function Adapter:ImportData(data)
    return self:ValidateImport(data)
end

function Integration.TryRegister()
    if registered or not ns.Database.IsReady() or type(RHToolsCore) ~= "table" then return end
    local core = RHToolsCore
    if type(core.IsInitialized) ~= "function" or type(core.RegisterAddon) ~= "function" then
        ns:WarnOnce("RHTOOLS_REGISTRATION_ERROR", "incompatible API")
        return
    end
    local ok, initialized = pcall(core.IsInitialized, core)
    if not ok or initialized ~= true then
        ns:WarnOnce("RHTOOLS_REGISTRATION_ERROR", "core not initialized")
        return
    end
    local success, result, reason = pcall(core.RegisterAddon, core, addonName, Adapter)
    if not success or result ~= true then
        ns:WarnOnce("RHTOOLS_REGISTRATION_ERROR", tostring(reason or result or "no registration result"))
        return
    end
    registered = true
end

ns:RegisterCallback("DATABASE_READY", Integration.TryRegister)
