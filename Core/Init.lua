local addonName, ns = ...
ns.name = addonName
local locale = ns.Locales[GetLocale()] or {}
ns.L = setmetatable(locale, { __index = function(_, key) return rawget(ns.Locales.enUS, key) or key end })

local callbacks, warned = {}, {}

function ns:Message(key, ...)
    local message = self.L[key]
    if select("#", ...) > 0 then message = message:format(...) end
    DEFAULT_CHAT_FRAME:AddMessage(("|cff00ccff[%s]|r %s"):format(addonName, message))
end

function ns:Debug(...)
    if not self.Database or not self.Database.IsReady() or not self.Database.GetSetting("enableDebugLogging") then return end
    local parts = {}
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        if type(issecretvalue) ~= "function" or not issecretvalue(value) then
            parts[#parts + 1] = tostring(value)
        end
    end
    DEFAULT_CHAT_FRAME:AddMessage(("|cff00ccff[%s]|r %s"):format(addonName, table.concat(parts, " ")))
end

function ns:WarnOnce(key, detail)
    local id = key .. (detail or "")
    if warned[id] then return end
    warned[id] = true
    if detail then self:Message(key, detail) else self:Message(key) end
end

function ns:RegisterCallback(event, handler)
    assert(type(handler) == "function")
    local list = callbacks[event]
    if not list then
        list = {}; callbacks[event] = list
    end
    for _, existing in ipairs(list) do if existing == handler then return end end
    list[#list + 1] = handler
end

function ns:FireCallback(event, ...)
    local list = callbacks[event]
    if not list then return end
    for index = 1, #list do
        local ok, err = pcall(list[index], ...)
        if not ok then
            self:WarnOnce("CALLBACK_ERROR", tostring(err))
            -- Preserve the traceback/error channel used by BugGrabber and scriptErrors.
            geterrorhandler()(err)
        end
    end
end

function ns:SetSetting(key, value)
    if self.Tracking and self.started then
        -- Settle the old state and then rebase across a tracking toggle.
        if key == "enableGoldTracking" then self.Tracking.TrackMoney() end
        if key == "enableXPTracking" then self.Tracking.TrackXP() end
    end
    return self.Database.SetSetting(key, value)
end

local snapshot = {}
function ns:GetSnapshot()
    if not self.Database.IsReady() then return nil end
    local db = self.Database
    local now = time()
    snapshot.sessionGold = db.GetData("session", "moneyCopper")
    snapshot.sessionSpent = db.GetData("session", "moneySpentCopper")
    snapshot.totalGold = db.GetData("totals", "moneyCopper")
    snapshot.totalSpent = db.GetData("totals", "moneySpentCopper")
    snapshot.sessionItemsLooted = db.GetData("session", "itemLootCount")
    snapshot.totalItemsLooted = db.GetData("totals", "itemLootCount")
    snapshot.sessionItemQualities = db.GetData("session", "itemQualityValues")
    snapshot.sessionItemQualityCounts = db.GetData("session", "itemHeldQualityCounts")
    snapshot.sessionItemValue = db.GetData("session", "itemValueCopper")
    snapshot.totalItemValue = db.GetData("totals", "itemValueCopper")
    snapshot.sessionGoldTotal = math.min(9007199254740991,
        snapshot.sessionGold - snapshot.sessionSpent + snapshot.sessionItemValue)
    snapshot.totalGoldTotal = snapshot.totalGold - snapshot.totalSpent
    snapshot.sessionXP = db.GetData("session", "xp")
    snapshot.mobXPAvailable, snapshot.mobXPCount, snapshot.mobXPSum = self.Tracking.GetMobXP()
    snapshot.mobXPEnabled = db.GetSetting("enableXPTracking")
    snapshot.xpIncomplete = db.GetData("session", "xpIncomplete")
    snapshot.elapsed = math.max(0, now - db.GetData("session", "startedAt"))
    snapshot.xpElapsed = self.PlayedTime.TrackingElapsed("xp", now)
    snapshot.goldElapsed = self.PlayedTime.TrackingElapsed("gold", now)
    snapshot.playerName = self.API.GetPlayerName()
    snapshot.level = self.API.GetUnitLevel()
    snapshot.currentXP = self.API.GetUnitXP()
    snapshot.requiredXP = self.API.GetUnitXPMax()
    snapshot.restedBonusXP = self.API.GetRestedBonusXP()
    snapshot.maxLevel = self.API.IsMaxLevel()
    snapshot.totalPlayed, snapshot.levelPlayed = self.PlayedTime.Get()
    return snapshot -- Read-only, reused until the next snapshot; never retain it in UI.
end
