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
    [4] = function(data)
        for _, name in ipairs({ "totals", "session" }) do
            local values = section(data, name)
            if type(values.itemHoldings) ~= "table" then values.itemHoldings = {} end
            if values.itemValueCopper == nil then values.itemValueCopper = 0 end
            if values.itemLootCount == nil then values.itemLootCount = 0 end
        end
    end,
    [5] = function(data)
        local session = section(data, "session")
        if type(session.itemQualityCounts) ~= "table" then
            session.itemQualityCounts = { unknown = U.NonNegative(session.itemLootCount, 0) }
        end
        if type(session.itemQualityPending) ~= "table" then session.itemQualityPending = {} end
    end,
    [6] = function(data)
        local session = section(data, "session")
        session.xpPausedSeconds = 0
        session.goldPausedSeconds = 0
    end,
    [7] = function(data)
        local settings = section(data, "settings")
        local previousSource = U.Setting("tsmPriceSource", settings.tsmPriceSource)
        for quality = 0, 7 do
            for _, source in ipairs(C.TSMPriceSources) do
                local key = "goldPrice_q" .. quality .. "_" .. source
                if settings[key] == nil then settings[key] = source == previousSource end
            end
        end
    end,
    [8] = function(data)
        local session = section(data, "session")
        if session.goldSessionStopped == nil then session.goldSessionStopped = false end
    end,
    [9] = function(data)
        if type(data.character) ~= "table" then data.character = {} end
    end,
    [10] = function(data)
        for _, name in ipairs({ "totals", "session" }) do
            local values = section(data, name)
            if type(values.zones) ~= "table" then
                local unknown = {}
                for _, key in ipairs({ "xp", "kills", "moneyCopper", "moneySpentCopper", "itemLootCount" }) do
                    unknown[key] = U.NonNegative(values[key], 0)
                end
                values.zones = { unknown = unknown }
            end
        end
    end,
}

local function updatePause(session, kind, running, now)
    local pausedAt = session[kind .. "PausedAt"]
    if running then
        if pausedAt then
            session[kind .. "PausedSeconds"] = session[kind .. "PausedSeconds"] + math.max(0, now - pausedAt)
        end
        session[kind .. "PausedAt"] = nil
    elseif not pausedAt then
        session[kind .. "PausedAt"] = now
    end
end

local function normalizeQualities(session)
    local counts = type(session.itemQualityCounts) == "table" and session.itemQualityCounts or
        { unknown = session.itemLootCount }
    local normalized = { unknown = U.NonNegative(counts.unknown, 0) }
    for quality = 0, 7 do normalized[quality] = U.NonNegative(counts[quality], 0) end
    session.itemQualityCounts = normalized
    local pending = type(session.itemQualityPending) == "table" and session.itemQualityPending or {}
    local ids, cleaned, remaining = {}, {}, normalized.unknown
    for rawID in pairs(pending) do
        local id = U.NonNegative(rawID)
        if id and id > 0 then ids[#ids + 1] = id end
    end
    table.sort(ids)
    for index = 1, math.min(#ids, C.MaxTrackedItemTypes) do
        local id = ids[index]
        local count = U.NonNegative(pending[id] or pending[tostring(id)], 0)
        count = math.min(count, remaining)
        if count > 0 and not cleaned[id] then
            cleaned[id], remaining = count, remaining - count
        end
    end
    session.itemQualityPending = cleaned
end

local function normalizeHoldings(holdings)
    local ids, normalized, value = {}, {}, 0
    if type(holdings) ~= "table" then return normalized, value end
    for rawID in pairs(holdings) do
        local id = U.NonNegative(rawID)
        if id and id > 0 then ids[#ids + 1] = id end
    end
    table.sort(ids)
    for index = 1, math.min(#ids, C.MaxTrackedItemTypes) do
        local id = ids[index]
        local item = holdings[id] or holdings[tostring(id)]
        if type(item) == "table" then
            local count, price = U.NonNegative(item.count), U.NonNegative(item.unitPrice)
            local quality = U.NonNegative(item.quality)
            if count and count > 0 and price then
                local itemValue = U.NonNegative(count * price)
                if itemValue then
                    normalized[id] = {
                        count = count,
                        unitPrice = price,
                        vendorPrice = U.NonNegative(item.vendorPrice),
                        quality = quality and quality <= 7 and quality or nil,
                        priceKnown = item.priceKnown == true or
                            price > 0
                    }
                    value = math.min(9007199254740991, value + itemValue)
                end
            end
        end
    end
    return normalized, value
end

local function zoneKeys(values)
    local keys = {}
    for key in pairs(values.zones) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    return keys
end

local function zoneItemValues(values)
    local remaining = {}
    for id, item in pairs(values.itemHoldings) do remaining[id] = item.count end
    local zones = values.zones
    if type(zones.unknown) ~= "table" then zones.unknown = {} end
    local valueRemaining = values.itemValueCopper
    for _, key in ipairs(zoneKeys(values)) do
        local zone = zones[key]
        if type(zone) == "table" then
            if type(zone.itemHoldings) ~= "table" then zone.itemHoldings = {} end
            zone.itemValueCopper = 0
        end
    end
    for _, zone in pairs(zones) do
        if type(zone) == "table" then
            local cleaned = {}
            for id, count in pairs(zone.itemHoldings) do
                local itemID = U.NonNegative(id)
                local item = itemID and values.itemHoldings[itemID]
                local amount = math.min(U.NonNegative(count, 0), itemID and remaining[itemID] or 0)
                if item and amount > 0 then
                    cleaned[itemID] = (cleaned[itemID] or 0) + amount
                    remaining[itemID] = remaining[itemID] - amount
                    local contribution = math.min(valueRemaining, amount * item.unitPrice)
                    zone.itemValueCopper = zone.itemValueCopper + contribution
                    valueRemaining = valueRemaining - contribution
                end
            end
            zone.itemHoldings = cleaned
        end
    end
    local unknown = zones.unknown
    for id, amount in pairs(remaining) do
        if amount > 0 then
            local item = values.itemHoldings[id]
            unknown.itemHoldings[id] = (unknown.itemHoldings[id] or 0) + amount
            local contribution = math.min(valueRemaining, amount * item.unitPrice)
            unknown.itemValueCopper = unknown.itemValueCopper + contribution
            valueRemaining = valueRemaining - contribution
        end
    end
end

local function setItemValue(values)
    local holdings, value = normalizeHoldings(values.itemHoldings)
    values.itemHoldings, values.itemValueCopper = holdings, value
    zoneItemValues(values)
    local qualities, counts = { unknown = 0 }, { unknown = 0 }
    for quality = 0, 7 do qualities[quality], counts[quality] = 0, 0 end
    for _, item in pairs(holdings) do
        local key = item.quality or "unknown"
        qualities[key] = math.min(9007199254740991, qualities[key] + item.count * item.unitPrice)
        counts[key] = math.min(9007199254740991, counts[key] + item.count)
    end
    values.itemQualityValues, values.itemHeldQualityCounts = qualities, counts
end

local function addHoldings(values, itemID, quantity, unitPrice, quality, vendorPrice)
    local priceKnown = unitPrice ~= nil
    unitPrice = unitPrice or 0
    local item = values.itemHoldings[itemID]
    if not item then
        local count = 0
        for _ in pairs(values.itemHoldings) do count = count + 1 end
        if count >= C.MaxTrackedItemTypes then return false end
        item = { count = 0, unitPrice = unitPrice, priceKnown = priceKnown }
        values.itemHoldings[itemID] = item
    elseif priceKnown then
        item.unitPrice, item.priceKnown = unitPrice, true
    end
    if quality ~= nil then item.quality = quality end
    if vendorPrice ~= nil then item.vendorPrice = vendorPrice end
    item.count = U.NonNegative(item.count + quantity, item.count)
    return true
end

local function canTrackItemType(values, itemID)
    if values.itemHoldings[itemID] then return true end
    local count = 0
    for _ in pairs(values.itemHoldings) do count = count + 1 end
    return count < C.MaxTrackedItemTypes
end

local function zone(values, key)
    if type(values.zones[key]) ~= "table" then values.zones[key] = {} end
    return values.zones[key]
end

local function zoneHasSpace(values, key)
    if type(values.zones[key]) == "table" then return true end
    local count = 0
    for existing in pairs(values.zones) do if existing ~= "unknown" then count = count + 1 end end
    return count < C.MaxTrackedZones
end

local function addZoneCount(values, key, field, amount)
    local entry = zone(values, key)
    local old = U.NonNegative(entry[field], 0)
    entry[field] = U.NonNegative(old + amount, old)
end

local function hasItemZoneSpace(values, key, itemID)
    local current = zone(values, key)
    if type(current.itemHoldings) == "table" and current.itemHoldings[itemID] then return true end
    local count = 0
    for zoneKey, entry in pairs(values.zones) do
        if zoneKey ~= "unknown" and type(entry) == "table" and type(entry.itemHoldings) == "table" then
            for _ in pairs(entry.itemHoldings) do count = count + 1 end
        end
    end
    return count < C.MaxZoneItemEntries
end

local function addZoneItem(values, key, itemID, amount)
    local entry = zone(values, key)
    if type(entry.itemHoldings) ~= "table" then entry.itemHoldings = {} end
    entry.itemHoldings[itemID] = (entry.itemHoldings[itemID] or 0) + amount
end

local function validPosition(position)
    if type(position) ~= "table" or not C.AnchorPoints[position.point] or not C.AnchorPoints[position.relativePoint] then return nil end
    local x, y = U.Number(position.offsetX), U.Number(position.offsetY)
    if not x or not y or math.abs(x) > 10000 or math.abs(y) > 10000 then return nil end
    -- Only restore to UIParent: never anchor addon windows to arbitrary Blizzard frames.
    if position.relativeTo and position.relativeTo ~= "UIParent" then return nil end
    return {
        point = position.point,
        relativeTo = "UIParent",
        relativePoint = position.relativePoint,
        offsetX = x,
        offsetY =
            y
    }
end

function Database.Initialize()
    if ready then return true end
    local guid = ns.API.GetCharacter().guid
    if not guid then return false, "waiting" end
    local account = XPGoldTrackerDB
    if account == nil then account = { schemaVersion = 1, chars = {} } end
    if type(account) ~= "table" or account.schemaVersion ~= 1 or type(account.chars) ~= "table" then
        ns:WarnOnce("DATABASE_ERROR"); return false
    end
    local data = account.chars[guid]
    if data == nil then
        if XPGoldDB ~= nil and type(XPGoldDB) ~= "table" then
            ns:WarnOnce("DATABASE_ERROR"); return false
        end
        local old = XPGoldDB
        if old and type(old.character) == "table" and
            (old.character.identityConflict or (old.character.guid and old.character.guid ~= guid)) then
            ns:WarnOnce("CHARACTER_IDENTITY_ERROR"); return false
        end
        data = old and U.Copy(old) or {}
    end
    if type(data) ~= "table" then
        ns:WarnOnce("DATABASE_ERROR"); return false
    end
    if (data.guid and data.guid ~= guid) or (type(data.character) == "table" and
        (data.character.identityConflict or (data.character.guid and data.character.guid ~= guid))) then
        ns:WarnOnce("CHARACTER_IDENTITY_ERROR"); return false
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
        section(data[name], "zones")
        setItemValue(data[name])
    end
    normalizeQualities(data.session)
    data.session.startedAt = U.NonNegative(data.session.startedAt, time())
    data.session.goldStartedAt = U.NonNegative(data.session.goldStartedAt, data.session.startedAt)
    if data.session.startedAt == 0 or data.session.startedAt > time() then data.session.startedAt = time() end
    if data.session.goldStartedAt == 0 or data.session.goldStartedAt > time() then data.session.goldStartedAt = time() end
    data.session.xpIncomplete = data.session.xpIncomplete == true
    data.session.goldSessionStopped = data.session.goldSessionStopped == true
    for key in pairs(C.Settings) do data.settings[key] = U.Setting(key, data.settings[key]) end
    for _, kind in ipairs({ "xp", "gold" }) do
        local session = data.session
        session[kind .. "PausedSeconds"] = U.NonNegative(session[kind .. "PausedSeconds"], 0)
        local pausedAt = U.NonNegative(session[kind .. "PausedAt"])
        session[kind .. "PausedAt"] = pausedAt and math.min(pausedAt, time()) or nil
        local running = data.settings[kind == "xp" and "enableXPTracking" or "enableGoldTracking"]
        if kind == "gold" and session.goldSessionStopped then running = false end
        updatePause(session, kind, running, time())
    end
    for name, position in pairs(data.framePositions) do data.framePositions[name] = validPosition(position) end
    data.schemaVersion = C.SchemaVersion
    data.guid = guid
    account.chars[guid] = data
    XPGoldTrackerDB = account
    db, ready = data, true
    return true
end

function Database.IsReady() return ready end

local function validExportIdentity(identity)
    if type(issecretvalue) == "function" and issecretvalue(identity) then return false end
    if type(identity) ~= "table" then return false end
    if type(issecretvalue) == "function" and (issecretvalue(identity.version) or issecretvalue(identity.source)
        or issecretvalue(identity.invalid)) then return false end
    if identity.version ~= 1 or type(identity.source) ~= "string" or #identity.source > 64
        or not identity.source:match("^%d+%-%d+%-%d+%-%d+$") or identity.invalid then return false end
    for _, key in ipairs({ "sequence", "xp", "gold", "xpStartedAt", "goldStartedAt" }) do
        local value = identity[key]
        if type(issecretvalue) == "function" and issecretvalue(value) then return false end
        if type(value) ~= "number" or U.NonNegative(value) ~= value or value < 1 then return false end
    end
    return identity.xp <= identity.sequence and identity.gold <= identity.sequence and identity.xp ~= identity.gold
end

local function advanceExportIdentity(kind)
    local identity = db.exportIdentity
    if type(issecretvalue) == "function" and issecretvalue(identity) then return end
    if identity == nil then return end
    if not validExportIdentity(identity) or identity.sequence >= 9007199254740991 then
        if type(identity) == "table" then identity.invalid = true end
        return
    end
    identity.sequence = identity.sequence + 1
    identity[kind] = identity.sequence
    identity[kind .. "StartedAt"] = db.session[kind == "xp" and "startedAt" or "goldStartedAt"]
end

function Database.GetExportContext()
    if not ready then return nil, "Database not ready" end
    local character = db.character
    if type(character) ~= "table"
        or (type(issecretvalue) == "function" and issecretvalue(character.identityConflict))
        or character.identityConflict then return nil, "Character identity unavailable" end
    local guid = character.guid
    if (type(issecretvalue) == "function" and issecretvalue(guid)) or type(guid) ~= "string"
        or #guid == 0 or #guid > 128 or not guid:match("^[!-~]+$") then
        return nil, "Character identity unavailable"
    end
    if type(issecretvalue) == "function" and issecretvalue(db.exportIdentity) then
        return nil, "Invalid export identity"
    end
    if db.exportIdentity == nil then
        db.exportIdentity = {
            version = 1,
            source = ("%.0f-%09d-%09d-%09d"):format(time(), math.random(0, 999999999),
                math.random(0, 999999999), math.random(0, 999999999)),
            sequence = 2, xp = 1, gold = 2,
            xpStartedAt = db.session.startedAt, goldStartedAt = db.session.goldStartedAt,
        }
    end
    local identity = db.exportIdentity
    if not validExportIdentity(identity) then return nil, "Invalid export identity" end
    if identity.xpStartedAt ~= db.session.startedAt then advanceExportIdentity("xp") end
    if identity.goldStartedAt ~= db.session.goldStartedAt then advanceExportIdentity("gold") end
    if not validExportIdentity(identity) then return nil, "Invalid export identity" end
    local characterCopy, playedCopy = {}, nil
    for _, key in ipairs({ "guid", "name", "firstName", "lastName", "realm", "class", "level", "faction", "race" }) do
        characterCopy[key] = character[key]
    end
    if type(db.played) == "table" then
        playedCopy = {}
        for _, key in ipairs({ "totalSeconds", "levelSeconds", "level", "receivedAt" }) do
            playedCopy[key] = db.played[key]
        end
    end
    return {
        character = characterCopy, played = playedCopy,
        source = identity.source, xpID = identity.source .. ":" .. ("%.0f"):format(identity.xp),
        goldID = identity.source .. ":" .. ("%.0f"):format(identity.gold),
    }
end

function Database.UpdateCharacter(character)
    if not ready or type(character) ~= "table" then return end
    if type(db.character) ~= "table" then db.character = {} end
    local current = db.character
    if character.guid and db.guid and character.guid ~= db.guid then
        current.guid, current.identityConflict = nil, true
        db.guid = nil
        ns:WarnOnce("CHARACTER_IDENTITY_ERROR")
    end
    if current.identityConflict then
        ns:WarnOnce("CHARACTER_IDENTITY_ERROR")
        return false
    else
        if character.name then
            current.name, current.firstName, current.lastName = character.name, character.firstName, character.lastName
        end
        for _, key in ipairs({ "guid", "realm", "class", "level", "faction", "race" }) do
            if character[key] ~= nil then current[key] = character[key] end
        end
        for _, key in ipairs({ "guid", "name", "firstName", "lastName", "realm", "class", "level", "faction", "race" }) do
            db[key] = current[key]
        end
    end
    return true
end

function Database.SetPlayed(total, levelSeconds, level, receivedAt)
    if not ready then return end
    db.played = { totalSeconds = total, levelSeconds = levelSeconds, level = level, receivedAt = receivedAt }
end

function Database.ResolveZone(key, name, locale)
    if not ready then return "unknown" end
    if key ~= "unknown" and (not zoneHasSpace(db.totals, key) or not zoneHasSpace(db.session, key)) then
        ns:WarnOnce("ZONE_TRACKING_LIMIT")
        key, name = "unknown", nil
    end
    local totalZone, sessionZone = zone(db.totals, key), zone(db.session, key)
    if name then
        totalZone.name, sessionZone.name = name, name
        totalZone.nameLocale, sessionZone.nameLocale = locale, locale
    end
    return key
end

function Database.AddZoneTime(key, seconds, goldRunning)
    if not ready or seconds <= 0 then return end
    addZoneCount(db.totals, key, "seconds", seconds)
    addZoneCount(db.session, key, "seconds", seconds)
    if goldRunning then addZoneCount(db.session, key, "goldSeconds", seconds) end
end

function Database.EndSession(now)
    if ready then
        db.session.endedAt = now
        db.capturedAt = now
    end
end

function Database.ResumeSession()
    if ready then db.session.endedAt = nil end
end

function Database.GetSetting(key) return ready and db.settings[key] end

function Database.SetSetting(key, value)
    if not ready or not C.Settings[key] then return false end
    value = U.Setting(key, value)
    if db.settings[key] == value then return false end
    local kind = key == "enableXPTracking" and "xp" or key == "enableGoldTracking" and "gold"
    if kind == "gold" and ns.started then ns.Zones.Refresh() end
    if kind then
        local running = value and (kind ~= "gold" or not db.session.goldSessionStopped)
        updatePause(db.session, kind, running, time())
    end
    db.settings[key] = value
    if kind == "gold" and ns.started then ns.Zones.Refresh() end
    ns:FireCallback("SETTINGS_CHANGED", key, value)
    return true
end

function Database.IsGoldSessionRunning()
    return ready and not db.session.goldSessionStopped
end

function Database.SetGoldSessionRunning(running)
    if not ready or type(running) ~= "boolean" or running == (not db.session.goldSessionStopped) then return false end
    if ns.started then ns.Zones.Refresh() end
    db.session.goldSessionStopped = not running
    updatePause(db.session, "gold", running and db.settings.enableGoldTracking, time())
    if ns.started then ns.Zones.Refresh() end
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
    local old = db[name][key] or 0
    Database.SetData(name, key, old + amount)
    if key == "xp" or key == "kills" or key == "moneyCopper" or key == "moneySpentCopper" then
        local actual = db[name][key] - old
        if actual > 0 then addZoneCount(db[name], ns.Zones.Get(), key, actual) end
    end
end

function Database.AddItemLoot(itemID, quantity, unitPrice, quality, vendorPrice)
    if not ready then return false end
    itemID, quantity = U.NonNegative(itemID), U.NonNegative(quantity)
    unitPrice = U.NonNegative(unitPrice)
    if not itemID or itemID == 0 or not quantity or quantity == 0 then return false end
    quality = U.NonNegative(quality)
    if quality and quality > 7 then quality = nil end
    if quality then Database.ResolveItemQuality(itemID, quality) end
    local sessionRunning = Database.IsGoldSessionRunning()
    local zoneKey = ns.Zones.Get()
    local canTrack = canTrackItemType(db.totals, itemID)
        and (not sessionRunning or canTrackItemType(db.session, itemID))
    local itemZone = zoneKey
    if canTrack and itemZone ~= "unknown" and
        (not hasItemZoneSpace(db.totals, itemZone, itemID)
            or (sessionRunning and not hasItemZoneSpace(db.session, itemZone, itemID))) then
        itemZone = "unknown"
        ns:WarnOnce("ZONE_ITEM_TRACKING_LIMIT")
    end
    for _, name in ipairs({ "session", "totals" }) do
        if name == "totals" or sessionRunning then
            local values = db[name]
            local oldCount = values.itemLootCount
            values.itemLootCount = U.NonNegative(values.itemLootCount + quantity, values.itemLootCount)
            addZoneCount(values, zoneKey, "itemLootCount", values.itemLootCount - oldCount)
            if canTrack then
                local previous = values.itemHoldings[itemID] and values.itemHoldings[itemID].count or 0
                addHoldings(values, itemID, quantity, unitPrice, quality, vendorPrice)
                local actual = values.itemHoldings[itemID].count - previous
                addZoneItem(values, itemZone, itemID, actual)
                setItemValue(values)
            end
        end
    end
    if sessionRunning then
        local session, key = db.session, quality or "unknown"
        session.itemQualityCounts[key] = U.NonNegative(session.itemQualityCounts[key] + quantity,
            session.itemQualityCounts[key])
        if not quality then
            local pending = session.itemQualityPending
            local size = 0
            for _ in pairs(pending) do size = size + 1 end
            if pending[itemID] or size < C.MaxTrackedItemTypes then
                pending[itemID] = U.NonNegative((pending[itemID] or 0) + quantity, pending[itemID] or 0)
            end
        end
    end
    if not canTrack then ns:WarnOnce("ITEM_TRACKING_LIMIT") end
    return true
end

local function updateItemValue(values, name, dirty, item)
    -- Invalid products must be removed immediately, before later updates can find the item.
    if dirty and U.NonNegative(item.count * item.unitPrice) then
        dirty[name] = true
    else
        setItemValue(values)
        if dirty then dirty[name] = nil end
    end
end

local function resolveItemQuality(itemID, quality, dirty)
    if not ready then return false end
    itemID, quality = U.NonNegative(itemID), U.NonNegative(quality)
    if not itemID or not quality or quality > 7 then return false end
    local session = db.session
    local changed = false
    for _, name in ipairs({ "session", "totals" }) do
        local item = db[name].itemHoldings[itemID]
        if item and item.quality ~= quality then
            item.quality = quality
            updateItemValue(db[name], name, dirty, item)
            changed = true
        end
    end
    local pending = session.itemQualityPending[itemID]
    if not pending then return changed end
    local counts = session.itemQualityCounts
    local amount = math.min(pending, counts.unknown, 9007199254740991 - counts[quality])
    counts.unknown, counts[quality] = counts.unknown - amount, counts[quality] + amount
    session.itemQualityPending[itemID] = nil
    return changed or amount > 0
end

function Database.ResolveItemQuality(itemID, quality)
    return resolveItemQuality(itemID, quality)
end

function Database.GetPendingQualityIDs()
    local ids = {}
    if ready then for itemID in pairs(db.session.itemQualityPending) do ids[#ids + 1] = itemID end end
    return ids
end

function Database.HasTrackedItemData(itemID)
    if not ready then return false end
    return db.totals.itemHoldings[itemID] ~= nil
        or db.session.itemHoldings[itemID] ~= nil
        or db.session.itemQualityPending[itemID] ~= nil
end

local function setItemPrice(itemID, unitPrice, vendorPrice, dirty)
    if not ready then return false end
    itemID, unitPrice = U.NonNegative(itemID), U.NonNegative(unitPrice)
    if not itemID or not unitPrice then return false end
    local hasVendorPrice = vendorPrice ~= nil
    if hasVendorPrice then vendorPrice = U.NonNegative(vendorPrice) end
    local found = false
    for _, name in ipairs({ "session", "totals" }) do
        local item = db[name].itemHoldings[itemID]
        if item then
            if item.unitPrice ~= unitPrice or item.priceKnown ~= true
                or (hasVendorPrice and item.vendorPrice ~= vendorPrice) then
                item.unitPrice, item.priceKnown = unitPrice, true
                if hasVendorPrice then item.vendorPrice = vendorPrice end
                updateItemValue(db[name], name, dirty, item)
            end
            found = true
        end
    end
    return found
end

function Database.SetItemPrice(itemID, unitPrice, vendorPrice)
    return setItemPrice(itemID, unitPrice, vendorPrice)
end

function Database.SetItemValuations(valuations)
    local dirty, changed = {}, false
    for _, valuation in ipairs(valuations) do
        if valuation.price ~= nil and setItemPrice(valuation.itemID, valuation.price, valuation.vendorPrice, dirty) then
            changed = true
        end
        if valuation.quality ~= nil and resolveItemQuality(valuation.itemID, valuation.quality, dirty) then
            changed = true
        end
    end
    for _, name in ipairs({ "session", "totals" }) do
        if dirty[name] then setItemValue(db[name]) end
    end
    return changed
end

function Database.GetTrackedItem(name, itemID)
    if not ready or (name ~= "session" and name ~= "totals") then return 0, 0 end
    local item = db[name].itemHoldings[itemID]
    if not item then return 0, 0 end
    return item.count, item.unitPrice, item.priceKnown == true or item.unitPrice > 0, item.vendorPrice, item.quality
end

function Database.GetTrackedItemIDs()
    if not ready then return {} end
    local ids = {}
    for itemID in pairs(db.totals.itemHoldings) do ids[#ids + 1] = itemID end
    table.sort(ids)
    return ids
end

function Database.ConsumeSoldItems(itemID, quantity)
    if not ready then return 0 end
    itemID, quantity = U.NonNegative(itemID), U.NonNegative(quantity)
    if not itemID or not quantity or quantity == 0 then return 0 end
    local totalItem = db.totals.itemHoldings[itemID]
    local consumed = math.min(quantity, totalItem and totalItem.count or 0)
    if consumed == 0 then return 0 end
    local sessionItem = db.session.itemHoldings[itemID]
    local oldQuantity = math.max(0, totalItem.count - (sessionItem and sessionItem.count or 0))
    local sessionConsumed = math.max(0, consumed - oldQuantity)
    local remainingOld = consumed - sessionConsumed
    for _, key in ipairs(zoneKeys(db.totals)) do
        local totalZone = db.totals.zones[key]
        local sessionZone = db.session.zones[key]
        local totalItems = type(totalZone) == "table" and totalZone.itemHoldings or nil
        local sessionItems = type(sessionZone) == "table" and sessionZone.itemHoldings or nil
        local count = totalItems and totalItems[itemID] or 0
        local sessionCount = sessionItems and sessionItems[itemID] or 0
        local removed = math.min(remainingOld, math.max(0, count - sessionCount))
        if removed > 0 then
            totalItems[itemID] = count > removed and count - removed or nil
            remainingOld = remainingOld - removed
        end
    end
    local remainingSession = sessionConsumed
    for _, key in ipairs(zoneKeys(db.session)) do
        local sessionZone, totalZone = db.session.zones[key], db.totals.zones[key]
        local sessionItems = type(sessionZone) == "table" and sessionZone.itemHoldings or nil
        local totalItems = type(totalZone) == "table" and totalZone.itemHoldings or nil
        local count = sessionItems and sessionItems[itemID] or 0
        local totalCount = totalItems and totalItems[itemID] or 0
        local removed = math.min(remainingSession, count, totalCount)
        if removed > 0 then
            sessionItems[itemID] = count > removed and count - removed or nil
            totalItems[itemID] = totalCount > removed and totalCount - removed or nil
            remainingSession = remainingSession - removed
        end
    end
    for _, name in ipairs({ "session", "totals" }) do
        local values, item = db[name], db[name].itemHoldings[itemID]
        local removed = name == "totals" and consumed or math.min(sessionConsumed, item and item.count or 0)
        if item and removed > 0 then
            item.count = item.count - removed
            if item.count == 0 then values.itemHoldings[itemID] = nil end
            setItemValue(values)
        end
    end
    return consumed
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
    session.goldSessionStopped = false
    session.startedAt, session.goldStartedAt = time(), time()
    session.xpPausedSeconds, session.goldPausedSeconds = 0, 0
    session.xpPausedAt = not db.settings.enableXPTracking and time() or nil
    session.goldPausedAt = not db.settings.enableGoldTracking and time() or nil
    session.moneyCopper, session.moneySpentCopper, session.xp, session.xpThisLevel = 0, 0, 0, 0
    session.kills, session.endedAt, session.zones = 0, nil, {}
    session.itemLootCount, session.itemValueCopper, session.itemHoldings = 0, 0, {}
    setItemValue(session)
    session.itemQualityCounts, session.itemQualityPending = {}, {}
    normalizeQualities(session)
    session.startingLevel, session.xpIncomplete = ns.API.GetUnitLevel() or 0, false
    advanceExportIdentity("xp")
    advanceExportIdentity("gold")
end

function Database.ResetGoldSession()
    if not ready then return end
    if ns.started then ns.Zones.Refresh() end
    db.session.moneyCopper, db.session.moneySpentCopper, db.session.goldStartedAt = 0, 0, time()
    db.session.goldPausedSeconds = 0
    db.session.goldPausedAt = (not db.settings.enableGoldTracking or db.session.goldSessionStopped) and time() or nil
    db.session.itemLootCount, db.session.itemValueCopper, db.session.itemHoldings = 0, 0, {}
    for _, entry in pairs(db.session.zones) do
        if type(entry) == "table" then
            entry.moneyCopper, entry.moneySpentCopper, entry.itemLootCount = 0, 0, 0
            entry.itemHoldings, entry.itemValueCopper, entry.goldSeconds = {}, 0, 0
        end
    end
    setItemValue(db.session)
    db.session.itemQualityCounts, db.session.itemQualityPending = {}, {}
    normalizeQualities(db.session)
    advanceExportIdentity("gold")
end
