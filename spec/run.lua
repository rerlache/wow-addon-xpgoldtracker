-- Standalone test APIs are not part of the WoW runtime annotations.
---@diagnostic disable: duplicate-set-field
---@diagnostic disable-next-line: undefined-global
local io, dofile = io, dofile
local Mock = dofile("spec/support/wow.lua")
local failed, passed = 0, 0
local function equal(actual, expected)
    assert(actual == expected, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function test(name, run)
    local firstWorld = #Mock.Worlds + 1
    local ok, err = pcall(function()
        run()
        for index = firstWorld, #Mock.Worlds do
            local world = Mock.Worlds[index]
            if not world.allowErrors then assert(#world.errors == 0, table.concat(world.errors, "\n")) end
        end
    end)
    if ok then
        passed = passed + 1
        io.write("PASS ", name, "\n")
    else
        failed = failed + 1
        io.write("FAIL ", name, ": ", tostring(err), "\n")
    end
end

test("TOC cold load has no Lua errors", function()
    Mock.New():Load()
end)

test("compatibility wrappers belong to API table", function()
    local w = Mock.New():Load()
    local ns = w.ns
    equal(type(ns.API.GetMoney), "function")
    equal(ns.API.GetMoney(), 1000)
end)

test("event dispatcher really registers game events", function()
    local w = Mock.New():Load():Start()
    assert(w.registrations.PLAYER_MONEY, "PLAYER_MONEY is not registered")
    assert(w.registrations.PLAYER_ENTERING_WORLD, "world-entry event is not registered")
    assert(w.registrations.CHAT_MSG_LOOT, "CHAT_MSG_LOOT is not registered")
    assert(w.registrations.UPDATE_EXHAUSTION, "UPDATE_EXHAUSTION is not registered")
    assert(w.registrations.MERCHANT_SHOW, "MERCHANT_SHOW is not registered")
end)

test("disabled gold tracking never accumulates money", function()
    local w = Mock.New():Load():Start()
    w.ns.Database.SetSetting("enableGoldTracking", false)
    w.money = 1250
    w:Fire("PLAYER_MONEY")
    w:Tick(1)
    equal(w.env.XPGoldDB.session.moneyCopper, 0)
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, "|Hitem:100:0|h[Test item]|h"))
    equal(w.env.XPGoldDB.session.itemLootCount, 0)
end)

test("SavedVariables are untouched until the matching ADDON_LOADED", function()
    local w = Mock.New():Load()
    equal(w.env.XPGoldDB, nil)
    w:Fire("ADDON_LOADED", "OtherAddon")
    equal(w.env.XPGoldDB, nil)
    w:Fire("ADDON_LOADED", "XPGoldTracker")
    equal(w.env.XPGoldDB.schemaVersion, 5)
end)

test("gold income and expenses are independent and samples idempotent", function()
    local w = Mock.New():Load():Start()
    w.money = 1250; w:Fire("PLAYER_MONEY"); w:Fire("PLAYER_MONEY")
    w.money = 1100; w:Fire("PLAYER_MONEY")
    equal(w.env.XPGoldDB.session.moneyCopper, 250)
    equal(w.env.XPGoldDB.session.moneySpentCopper, 150)
    equal(w.env.XPGoldDB.totals.moneyCopper, 250)
end)

test("localized loot counts and vendor value contribute to combined totals", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1001, "|Hitem:1001:0|h[Test ore]|h"
    w.items[itemID] = { name = "Test ore", link = link, sellPrice = 37 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 3))
    equal(w.env.XPGoldDB.session.itemLootCount, 3)
    equal(w.env.XPGoldDB.totals.itemLootCount, 3)
    equal(w.env.XPGoldDB.session.itemValueCopper, 111)
    equal(w.ns:GetSnapshot().sessionGoldTotal, 111)
    equal(w.ns.UI.windows.gold.qualityLabels[1]:GetText(), "|cffffffffCommon: 3|r")
    equal(w.ns.UI.windows.gold.sessionItemValueValue:GetText(), w.ns.Utils.Currency(111))
    equal(w.ns.UI.windows.gold.sessionTotalValue:GetText(), w.ns.Utils.Currency(111))
    equal(w.ns.UI.windows.gold.sessionCashLabel.point[1], "TOPLEFT")
    equal(w.ns.UI.windows.gold.sessionCashValue.point[1], "TOPRIGHT")
end)

test("currency denominations use distinct gold, silver, and copper colors", function()
    local w = Mock.New():Load():Start()
    equal(w.ns.Utils.Currency(123456), "|cffffd70012g|r |cffc7c7cf34s|r |cffeda55f56c|r")
    equal(w.ns.Utils.Currency(0), "|cffffd7000g|r |cffc7c7cf0s|r |cffeda55f0c|r")
    local german = Mock.New(nil, { locale = "deDE" }):Load():Start()
    equal(german.ns.Utils.Currency(123456), "|cffffd70012g|r |cffc7c7cf34s|r |cffeda55f56k|r")
end)

test("uncached vendor price is loaded later for tracked remaining loot", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1002, "|Hitem:1002:0|h[Cached later]|h"
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    equal(w.env.XPGoldDB.session.itemLootCount, 2)
    equal(w.env.XPGoldDB.session.itemValueCopper, 0)
    equal(w.itemRequests[1], itemID)
    w.items[itemID] = { name = "Cached later", link = link, sellPrice = 25 }
    w:Fire("ITEM_DATA_LOAD_RESULT", itemID, true)
    equal(w.env.XPGoldDB.session.itemValueCopper, 50)
end)

test("loot qualities are counted and colored independently of item values", function()
    local w = Mock.New():Load():Start()
    for quality = 0, 7 do
        local id = 2000 + quality
        local link = "|Hitem:" .. id .. ":0|h[Item]|h"
        w.items[id] = { name = "Item", link = link, quality = quality, sellPrice = 2 }
        w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, quality + 1))
        equal(w.ns:GetSnapshot().sessionItemQualities[quality], quality + 1)
    end
    local frame = w.ns.UI.windows.gold
    equal(frame.qualityLabels[0]:GetText(), "|cff9d9d9dPoor: 1|r")
    equal(frame.qualityLabels[2]:GetText(), "|cff1eff00Uncommon: 3|r")
    equal(frame.qualityLabels[3]:GetText(), "|cff0070ddRare: 4|r")
    equal(frame.qualityLabels[4]:GetText(), "|cffa335eeEpic: 5|r")
    equal(frame.qualityLabels.other:GetText(), "|cffe6cc80Other: 15|r")
    equal(frame.sessionItemsValue, nil); equal(frame.totalItemsValue, nil)
    equal(frame.qualityLabels[0].point[1], "TOPLEFT")
    equal(frame.qualityLabels[1].point[1], "TOPRIGHT")
    w.ns:SetSetting("goldFontSize", 20)
    equal(frame:GetHeight() >= 17 * 28 + 24, true)
end)

test("uncached item quality moves from unknown to the right category", function()
    local w = Mock.New():Load():Start()
    local id, link = 2101, "|Hitem:2101:0|h[Uncached]|h"
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 3))
    equal(w.ns:GetSnapshot().sessionItemQualities.unknown, 3)
    w.items[id] = { name = "Uncached", link = link, quality = 3, sellPrice = 25 }
    w:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(w.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    equal(w.ns:GetSnapshot().sessionItemQualities[3], 3)
    w:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(w.ns:GetSnapshot().sessionItemQualities[3], 3)
    equal(w.ns.UI.windows.gold.qualityLabels[3]:GetText(), "|cff0070ddRare: 3|r")
end)

test("pending qualities survive reload and are cleared by farm reset", function()
    local w = Mock.New():Load():Start()
    local id, link = 2102, "|Hitem:2102:0|h[Pending]|h"
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    local saved = w.env.XPGoldDB
    local reloaded = Mock.New(saved):Load():Start(true)
    equal(reloaded.itemRequests[1], id)
    reloaded.items[id] = { name = "Pending", link = link, quality = 2, sellPrice = 10 }
    reloaded:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(reloaded.ns:GetSnapshot().sessionItemQualities[2], 2)
    reloaded.ns:ResetGoldSession()
    equal(reloaded.ns:GetSnapshot().sessionItemQualities[2], 0)
    equal(reloaded.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    equal(saved.totals.itemLootCount, 2)
end)

test("quality counts track loot rather than remaining holdings after sales", function()
    local w = Mock.New():Load():Start()
    local id, link = 2103, "|Hitem:2103:0|h[Rare]|h"
    w.items[id] = { name = "Rare", link = link, quality = 3, sellPrice = 50 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    w.itemCounts[id] = 2; w:Fire("BAG_UPDATE_DELAYED"); w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 1; w.money = 1050
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(w.ns:GetSnapshot().sessionItemQualities[3], 2)
    equal(w.ns:GetSnapshot().sessionItemValue, 50)
end)

test("quality can resolve after a sold item's holdings are gone", function()
    local w = Mock.New():Load():Start()
    local id, link = 2104, "|Hitem:2104:0|h[Later quality]|h"
    w.secret = 99
    w.items[id] = { name = "Later quality", link = link, quality = 99, sellPrice = 50 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w.ns:GetSnapshot().sessionItemQualities.unknown, 1)
    equal(w.itemRequests[1], id)
    w.itemCounts[id] = 1; w:Fire("BAG_UPDATE_DELAYED"); w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 0; w.money = 1050
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(w.ns:GetSnapshot().sessionItemValue, 0)
    w.secret = nil; w.items[id].quality = 2
    w:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(w.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 1)
end)

test("quality data already cached on reload resolves before display", function()
    local w = Mock.New():Load():Start()
    local id, link = 2105, "|Hitem:2105:0|h[Cached]|h"
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    local reloaded = Mock.New(w.env.XPGoldDB):Load()
    reloaded.items[id] = { name = "Cached", link = link, quality = 4, sellPrice = 25 }
    reloaded:Start(true)
    equal(reloaded.ns:GetSnapshot().sessionItemQualities[4], 1)
    equal(reloaded.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    equal(reloaded.ns.UI.windows.gold.qualityLabels[4]:GetText(), "|cffa335eeEpic: 1|r")
end)

test("vendor sale moves tracked item value to actual cash without double counting", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1003, "|Hitem:1003:0|h[Sale ore]|h"
    w.items[itemID] = { name = "Sale ore", link = link, sellPrice = 50 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    w.itemCounts[itemID] = 2; w:Fire("BAG_UPDATE_DELAYED")
    w:Fire("MERCHANT_SHOW")
    w.itemCounts[itemID] = 1; w:Fire("BAG_UPDATE_DELAYED")
    w:Tick(0) -- inventory update can arrive before PLAYER_MONEY
    equal(w.env.XPGoldDB.session.itemValueCopper, 100)
    w.money = 1050; w:Fire("PLAYER_MONEY"); w:Tick(0)
    equal(w.env.XPGoldDB.session.moneyCopper, 50)
    equal(w.env.XPGoldDB.session.itemValueCopper, 50)
    equal(w.env.XPGoldDB.totals.itemValueCopper, 50)
    equal(w.ns:GetSnapshot().sessionGoldTotal, 100)
    equal(w.env.XPGoldDB.session.itemLootCount, 2)
    w:Fire("MERCHANT_CLOSED"); w:Tick(0)
end)

test("vendor sales consume older item holdings before the current farm session", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1006, "|Hitem:1006:0|h[Same ore]|h"
    w.items[itemID] = { name = "Same ore", link = link, sellPrice = 40 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    w.ns:ResetGoldSession()
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w.env.XPGoldDB.session.itemValueCopper, 40)
    equal(w.env.XPGoldDB.totals.itemValueCopper, 80)
    w.itemCounts[itemID] = 2; w:Fire("BAG_UPDATE_DELAYED")
    w:Fire("MERCHANT_SHOW")
    w.itemCounts[itemID] = 1; w.money = 1040
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(w.env.XPGoldDB.session.itemValueCopper, 40)
    equal(w.env.XPGoldDB.totals.itemValueCopper, 40)
    w:Fire("MERCHANT_CLOSED"); w:Tick(0)
end)

test("gold session reset clears session items but preserves lifetime item value", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1004, "|Hitem:1004:0|h[Session ore]|h"
    w.items[itemID] = { name = "Session ore", link = link, sellPrice = 99 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    w.ns:ResetGoldSession()
    equal(w.env.XPGoldDB.session.itemLootCount, 0)
    equal(w.env.XPGoldDB.session.itemValueCopper, 0)
    equal(w.env.XPGoldDB.totals.itemLootCount, 1)
    equal(w.env.XPGoldDB.totals.itemValueCopper, 99)
end)

test("turning gold tracking back on does not backfill disabled gains", function()
    local w = Mock.New():Load():Start()
    w.ns:SetSetting("enableGoldTracking", false)
    w.money = 2000
    w.ns:SetSetting("enableGoldTracking", true)
    w.money = 2100; w:Fire("PLAYER_MONEY")
    equal(w.env.XPGoldDB.session.moneyCopper, 100)
end)

test("invalid gold samples do not invent expenses or subsequent income", function()
    local w = Mock.New():Load():Start()
    w.money = nil; w:Fire("PLAYER_MONEY")
    w.money = 1500; w:Fire("PLAYER_MONEY")
    equal(w.env.XPGoldDB.session.moneySpentCopper, 0)
    equal(w.env.XPGoldDB.session.moneyCopper, 0)
    w.money = 1600; w:Fire("PLAYER_MONEY")
    equal(w.env.XPGoldDB.session.moneyCopper, 100)
end)

test("secret numbers are rejected before use", function()
    local w = Mock.New():Load():Start()
    w.secret = 1234567
    w.money, w.xp, w.level = w.secret, w.secret, w.secret
    equal(w.ns.API.GetMoney(), nil)
    equal(w.ns.API.GetUnitXP(), nil)
    equal(w.ns.API.GetUnitLevel(), nil)
    w:Fire("PLAYER_MONEY"); w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.env.XPGoldDB.totals.moneySpentCopper, 0)
    equal(w.env.XPGoldDB.totals.xp, 0)
end)

test("throwing APIs and non-finite numbers are unavailable, not zero", function()
    local w = Mock.New():Load():Start()
    w.env.GetMoney = function() error("unavailable") end
    equal(w.ns.API.GetMoney(), nil)
    w.env.GetMoney = function() return math.huge end
    equal(w.ns.API.GetMoney(), nil)
    w.env.GetMoney = function() return 0 / 0 end
    equal(w.ns.API.GetMoney(), nil)
end)

test("XP events are filtered to the player", function()
    local w = Mock.New():Load():Start()
    w.xp = 950
    w:Fire("PLAYER_XP_UPDATE", "party1")
    equal(w.env.XPGoldDB.session.xp, 0)
    w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.env.XPGoldDB.session.xp, 50)
end)

test("mob estimate uses the last ten kill messages, not quest XP", function()
    local w = Mock.New():Load():Start()
    local xp = w.ns.UI.windows.xp
    equal(xp.mobsText:GetText(), w.ns.L.MOBS_TO_LEVEL:format(w.ns.L.CALCULATING))
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 30 experience.")
    equal(xp.mobsText:GetText(), w.ns.L.MOBS_TO_LEVEL:format("~4"))
    for i = 1, 10 do
        w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 20 experience.")
    end
    local snapshot = w.ns:GetSnapshot()
    equal(snapshot.mobXPCount, 10); equal(snapshot.mobXPSum, 200)
    equal(xp.mobsText:GetText(), w.ns.L.MOBS_TO_LEVEL:format("~5"))
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "You gain 500 experience.")
    equal(w.ns:GetSnapshot().mobXPSum, 200)
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(xp.mobsText:GetText(), w.ns.L.MOBS_TO_LEVEL:format("~3"))
end)

test("mob XP formats support German, rested bonuses, and group bonuses", function()
    local w = Mock.New(nil, { locale = "deDE" }):Load():Start()
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf stirbt, Ihr bekommt 80 Erfahrung. (40 EP-Bonus durch Erholung)")
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf stirbt, Ihr bekommt 60 Erfahrung. (+10 Gruppenbonus)")
    local snapshot = w.ns:GetSnapshot()
    equal(snapshot.mobXPCount, 2); equal(snapshot.mobXPSum, 140)
    equal(w.ns.UI.windows.xp.mobsText:GetText(), w.ns.L.MOBS_TO_LEVEL:format("~2"))
end)

test("mob XP parser handles positional arguments and deduplicates chat line IDs", function()
    local w = Mock.New():Load()
    w.env.COMBATLOG_XPGAIN_FIRSTPERSON = "%2$d experience from %1$s."
    w:Start()
    local message = "25 experience from Wolf."
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", message, nil, nil, nil, nil, nil, nil, nil, nil, nil, 101)
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", message, nil, nil, nil, nil, nil, nil, nil, nil, nil, 101)
    equal(w.ns:GetSnapshot().mobXPCount, 1)
    equal(w.ns:GetSnapshot().mobXPSum, 25)
end)

test("mob estimates fail closed on unavailable data and disabled tracking", function()
    local w = Mock.New(nil, { failEvent = "CHAT_MSG_COMBAT_XP_GAIN" }):Load():Start()
    equal(w.ns.UI.windows.xp.mobsText:GetText(), w.ns.L.MOBS_TO_LEVEL:format(w.ns.L.UNAVAILABLE))
    local ok = Mock.New():Load():Start()
    ok:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 30 experience.")
    ok.ns:SetSetting("enableXPTracking", false)
    equal(ok.ns.UI.windows.xp.mobsText:GetText(), ok.ns.L.MOBS_TO_LEVEL:format(ok.ns.L.UNAVAILABLE))
    ok.ns:SetSetting("enableXPTracking", true)
    equal(ok.ns:GetSnapshot().mobXPCount, 0)
    ok.level = 60; ok.xp, ok.xpMax = 0, 0; ok:Fire("PLAYER_XP_UPDATE", "player")
    equal(ok.ns.UI.windows.xp.mobsText:GetText(), ok.ns.L.MOBS_TO_LEVEL:format(ok.ns.L.MAX_LEVEL))
end)

test("mob samples reset at level-up without accepting the old level", function()
    local w = Mock.New():Load():Start()
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 30 experience.")
    w:Fire("PLAYER_LEVEL_UP", 11)
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 30 experience.")
    equal(w.ns:GetSnapshot().mobXPCount, 0)
    w.level, w.xp, w.xpMax = 11, 50, 1200
    w:Fire("PLAYER_XP_UPDATE", "player")
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 40 experience.")
    equal(w.ns:GetSnapshot().mobXPCount, 1)
    w:Fire("PLAYER_LEVEL_UP", 11)
    equal(w.ns:GetSnapshot().mobXPCount, 1)
end)

test("missing level event arguments never lock out valid mob samples", function()
    local w = Mock.New():Load():Start()
    w.level, w.xp, w.xpMax = 11, 50, 1200
    w:Fire("PLAYER_XP_UPDATE", "player")
    w:Fire("PLAYER_LEVEL_UP")
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 40 experience.")
    equal(w.ns:GetSnapshot().mobXPCount, 1)
end)

test("secret and malformed mob messages are ignored", function()
    local w = Mock.New():Load():Start()
    w.secret = "Wolf dies, you gain 50 experience."
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", w.secret)
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 0 experience.")
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "You gain 30 experience.")
    equal(w.ns:GetSnapshot().mobXPCount, 0)
    w.secret = nil
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 50 experience.")
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 50 experience.")
    equal(w.ns:GetSnapshot().mobXPCount, 2)
end)

test("mob estimator is unavailable without any supported format", function()
    local w = Mock.New():Load()
    w.env.COMBATLOG_XPGAIN_FIRSTPERSON = nil
    w.env.COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = nil
    w.env.COMBATLOG_XPGAIN_EXHAUSTION1 = nil
    w:Start()
    equal(w.ns.UI.windows.xp.mobsText:GetText(), w.ns.L.MOBS_TO_LEVEL:format(w.ns.L.UNAVAILABLE))
end)

for _, levelEventFirst in ipairs({ true, false }) do
    test("level-up counts 150 XP exactly once; level event first=" .. tostring(levelEventFirst), function()
        local w = Mock.New():Load():Start()
        if levelEventFirst then w:Fire("PLAYER_LEVEL_UP", 11) end
        w.level, w.xp, w.xpMax = 11, 50, 1200
        w:Fire("PLAYER_XP_UPDATE", "player")
        if not levelEventFirst then w:Fire("PLAYER_LEVEL_UP", 11) end
        w:Tick(1)
        w:Fire("PLAYER_XP_UPDATE", "player")
        equal(w.env.XPGoldDB.session.xp, 150)
        equal(w.env.XPGoldDB.session.xpThisLevel, 50)
    end)
end

test("XP reset preceding the level API update retains the old baseline", function()
    local w = Mock.New():Load():Start()
    w.xp = 50; w:Fire("PLAYER_XP_UPDATE", "player")
    w.level, w.xpMax = 11, 1200
    w:Fire("PLAYER_LEVEL_UP", 11); w:Tick(1)
    equal(w.env.XPGoldDB.session.xp, 150)
end)

test("disabled XP tracking does not backfill", function()
    local w = Mock.New():Load():Start()
    w.ns:SetSetting("enableXPTracking", false)
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    w.ns:SetSetting("enableXPTracking", true)
    w.xp = 975; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.env.XPGoldDB.session.xp, 25)
end)

test("skipped levels are explicitly marked incomplete", function()
    local w = Mock.New():Load():Start()
    w.level, w.xp, w.xpMax = 13, 50, 1600
    w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.env.XPGoldDB.session.xpIncomplete, true)
    equal(w.env.XPGoldDB.session.xp, 150) -- known lower bound, no invented intermediate thresholds
end)

local function populated()
    return {
        schemaVersion = 2,
        totals = { moneyCopper = 6000, moneySpentCopper = 200, xp = 9000, kills = 42 },
        session = { startedAt = 9000, goldStartedAt = 9500, moneyCopper = 500, moneySpentCopper = 20, xp = 800, kills = 7 },
        settings = { showXPFrame = false, enableGoldTracking = false, xpFrameWidth = 540 },
        framePositions = { gold = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = 12, offsetY = 34 } },
    }
end

test("schema v3 migration adds empty item totals without changing gold", function()
    local saved = populated(); saved.schemaVersion = 3
    local w = Mock.New(saved):Load():Start(true)
    equal(saved.schemaVersion, 5)
    equal(saved.session.moneyCopper, 500); equal(saved.totals.moneyCopper, 6000)
    equal(saved.session.itemLootCount, 0); equal(saved.totals.itemValueCopper, 0)
    equal(type(saved.session.itemHoldings), "table")
end)

test("schema v4 migration preserves historical loot as unknown", function()
    local saved = populated(); saved.schemaVersion = 4
    saved.session.itemLootCount, saved.totals.itemLootCount = 7, 40
    local w = Mock.New(saved):Load():Start(true)
    equal(saved.schemaVersion, 5)
    equal(saved.session.itemQualityCounts.unknown, 7)
    equal(saved.session.itemQualityCounts[2], 0)
    equal(saved.totals.itemLootCount, 40)
    equal(w.ns.UI.windows.gold.qualityLabels.unknown:GetText(), "|cffb0b0b0Unknown: 7|r")
end)

test("reload preserves session, settings, positions and retired kills", function()
    local w = Mock.New(populated()):Load():Start(true)
    local data = w.env.XPGoldDB
    equal(data.session.startedAt, 9000); equal(data.session.goldStartedAt, 9500)
    equal(data.session.xp, 800); equal(data.session.moneyCopper, 500)
    equal(data.settings.enableGoldTracking, false); equal(data.settings.showXPFrame, false)
    equal(data.framePositions.gold.offsetX, 12); equal(data.totals.kills, 42)
    equal(data.session.kills, 7)
end)

test("relog starts a new session without touching lifetime or settings", function()
    local w = Mock.New(populated()):Load():Start(false)
    local data = w.env.XPGoldDB
    equal(data.session.startedAt, w.now); equal(data.session.goldStartedAt, w.now)
    equal(data.session.xp, 0); equal(data.session.moneyCopper, 0)
    equal(data.totals.moneyCopper, 6000); equal(data.totals.xp, 9000)
    equal(data.settings.xpFrameWidth, 540)
end)

test("zone transitions never reset or rebase a running session", function()
    local w = Mock.New():Load():Start()
    w.money = 1250; w:Fire("PLAYER_MONEY")
    local start = w.env.XPGoldDB.session.startedAt
    w:Tick(10); w:Fire("PLAYER_ENTERING_WORLD", false, false)
    equal(w.env.XPGoldDB.session.startedAt, start)
    equal(w.env.XPGoldDB.session.moneyCopper, 250)
end)

test("missing lifecycle flags fail closed rather than guessing reload", function()
    local w = Mock.New(populated()):Load()
    w:Fire("ADDON_LOADED", "XPGoldTracker")
    w:Fire("PLAYER_ENTERING_WORLD")
    equal(w.ns.started, nil)
    equal(w.env.XPGoldDB.session.moneyCopper, 500)
end)

test("farm reset settles pending money and only clears gold session", function()
    local w = Mock.New():Load():Start()
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    w:Tick(20)
    local xpStart = w.env.XPGoldDB.session.startedAt
    w.money = 1300 -- no event yet: reset must settle the old farm interval
    w.ns:ResetGoldSession()
    equal(w.env.XPGoldDB.totals.moneyCopper, 300)
    equal(w.env.XPGoldDB.session.moneyCopper, 0)
    equal(w.env.XPGoldDB.session.moneySpentCopper, 0)
    equal(w.env.XPGoldDB.session.goldStartedAt, w.now)
    equal(w.env.XPGoldDB.session.xp, 50)
    equal(w.env.XPGoldDB.session.startedAt, xpStart)
    w:Fire("PLAYER_MONEY")
    equal(w.env.XPGoldDB.session.moneyCopper, 0)
end)

test("future schemas are untouched and never start tracking", function()
    local saved = populated(); saved.schemaVersion = 99
    local w = Mock.New(saved):Load():Start()
    equal(w.env.XPGoldDB, saved); equal(saved.schemaVersion, 99)
    equal(w.ns.Database.IsReady(), false); equal(w.ns.started, nil)
    equal(saved.session.moneyCopper, 500)
end)

test("versionless and partially corrupt supported data are normalized", function()
    local saved = {
        totals = { xp = 125 },
        settings = { enableGoldTracking = "bad", xpFontSize = 100, xpFrameWidth = -3 },
        session =
        "bad"
    }
    local w = Mock.New(saved):Load():Start(true)
    equal(saved.schemaVersion, 5); equal(saved.totals.xp, 125)
    equal(saved.settings.enableGoldTracking, true)
    equal(saved.settings.xpFontSize, 20); equal(saved.settings.xpFrameWidth, 300)
    equal(w.env.XPGoldDB.session.moneyCopper, 0)
end)

test("database getters do not reinitialize or read player APIs", function()
    local w = Mock.New():Load():Start()
    w.env.UnitLevel = function() error("getters must not query the player") end
    for _ = 1, 100 do
        equal(w.ns.Database.GetSetting("xpFrameWidth"), 600)
        equal(w.ns.Database.GetData("session", "moneyCopper"), 0)
    end
end)

test("unregister stops delivery and failed registration can be retried", function()
    local options = { failEvent = "TEST_EVENT" }
    local w = Mock.New(nil, options):Load():Start()
    local count = 0
    local function handler() count = count + 1 end
    equal(w.ns.Events.Register("TEST_EVENT", handler), false)
    options.failEvent = nil
    equal(w.ns.Events.Register("TEST_EVENT", handler), true)
    w:Fire("TEST_EVENT"); equal(count, 1)
    w.ns.Events.Unregister("TEST_EVENT")
    w:Fire("TEST_EVENT"); equal(count, 1)
end)

test("failed money event uses fallback without counting twice", function()
    local w = Mock.New(nil, { failEvent = "PLAYER_MONEY" }):Load():Start()
    w.money = 1200; w:Tick(1); w:Tick(1)
    equal(w.env.XPGoldDB.session.moneyCopper, 200)
end)

test("played time is unavailable until a valid answer and then advances", function()
    local w = Mock.New():Load():Start()
    equal(w.requests, 1)
    equal(w.ns.PlayedTime.Get(), nil)
    w:Fire("TIME_PLAYED_MSG", 50000, 3000); w:Tick(5)
    local total, level = w.ns.PlayedTime.Get()
    equal(total, 50005); equal(level, 3005)
end)

test("callbacks are deduplicated and errors reach the WoW error handler", function()
    local w = Mock.New():Load()
    w.allowErrors = true
    local count = 0
    local function handler() count = count + 1 end
    w.ns:RegisterCallback("TEST", handler); w.ns:RegisterCallback("TEST", handler)
    w.ns:RegisterCallback("TEST", function() error("deliberate test") end)
    w.ns:FireCallback("TEST")
    equal(count, 1); equal(#w.errors, 1)
end)

test("locale keys stay synchronized and other locales use English fallback", function()
    local w = Mock.New(nil, { locale = "frFR" }):Load()
    for key in pairs(w.ns.Locales.enUS) do assert(w.ns.Locales.deDE[key], key) end
    for key in pairs(w.ns.Locales.deDE) do assert(w.ns.Locales.enUS[key], key) end
    equal(w.ns.L.TITLE, w.ns.Locales.enUS.TITLE)
    equal(w.ns.Utils.FormatNumber(1234567), "1,234,567")
    local de = Mock.New(nil, { locale = "deDE" }):Load()
    equal(de.ns.Utils.FormatNumber(1234567), "1.234.567")
end)

test("gold baseline is committed before callbacks can reenter tracking", function()
    local w = Mock.New():Load():Start()
    w.ns:RegisterCallback("TRACKING_CHANGED", function() w.ns.Tracking.TrackMoney() end)
    w.money = 1250; w:Fire("PLAYER_MONEY")
    equal(w.env.XPGoldDB.session.moneyCopper, 250)
end)

test("late played-time replies cannot restore the previous level clock", function()
    local w = Mock.New():Load():Start()
    w:Fire("PLAYER_LEVEL_UP", 11) -- UnitLevel may still be 10 in this handler
    w:Fire("TIME_PLAYED_MSG", 50000, 3000)
    w.level = 11; w:Tick(5)
    local total, level = w.ns.PlayedTime.Get()
    equal(total, 50005); equal(level, 5)
    equal(w.requests, 1) -- no ambiguous overlapping requests
end)

test("statistics frames are lazy and not created by PLAYER_LOGIN", function()
    local w = Mock.New():Load()
    equal(next(w.ns.UI.windows), nil)
    w:Fire("ADDON_LOADED", "XPGoldTracker"); w:Fire("PLAYER_LOGIN")
    equal(next(w.ns.UI.windows), nil)
    w:Fire("PLAYER_ENTERING_WORLD", true, false)
    assert(w.ns.UI.windows.gold); assert(w.ns.UI.windows.xp)
end)

test("played-time clocks are displayed in the XP frame", function()
    local w = Mock.New():Load():Start()
    local gold, xp = w.ns.UI.windows.gold, w.ns.UI.windows.xp
    equal(gold.totalPlayed, nil); equal(gold.levelPlayed, nil)
    assert(xp.totalPlayed and xp.levelPlayed)
    local columnWidth = (xp:GetWidth() - 24) / 3
    equal(xp.durationText.point[2], 12); equal(xp.durationText.point[3], -8)
    equal(xp.levelText.point[2], 12 + columnWidth); equal(xp.levelText.point[3], -8)
    equal(xp.remainingText.point[2], 12 + columnWidth * 2); equal(xp.remainingText.point[3], -8)
    equal(xp.bar.point[3], -12 - (w.ns.Database.GetSetting("xpFontSize") + 6))
    equal(xp.totalPlayed.point[2], 12); equal(xp.totalPlayed.point[3],
        -16 - (w.ns.Database.GetSetting("xpFontSize") + 6) * 2)
    equal(xp.etaText.point[2], 12 + columnWidth)
    equal(xp.levelPlayed.point[2], 12 + columnWidth * 2)
    equal(xp.etaText.justify, "CENTER")
    equal(xp.levelPlayed.justify, "RIGHT")
    w:Fire("TIME_PLAYED_MSG", 50000, 3000)
    equal(xp.totalPlayed:GetText(), w.ns.L.TOTAL_PLAYED:format(w.ns.Utils.Duration(50000)))
    equal(xp.levelPlayed:GetText(), w.ns.L.LEVEL_PLAYED:format(w.ns.Utils.Duration(3000)))
    equal(xp.mobsText.point[2], 12 + columnWidth)
    equal(xp.mobsText.point[3], -16 - (w.ns.Database.GetSetting("xpFontSize") + 6) * 3)
    equal(xp.mobsText.width, columnWidth)
    equal(xp.mobsText.justify, "CENTER")
    equal(xp.currentXPText.point[1], "LEFT")
    equal(xp.currentXPText.point[4], 8)
    equal(xp.currentXPText.point[2], xp.bar)
    equal(xp.requiredXPText.point[1], "RIGHT")
    equal(xp.requiredXPText.point[2], xp.bar)
    equal(xp.requiredXPText.point[4], -8)
    equal(xp.requiredXPText.justify, "RIGHT")
    equal(xp.currentXPText:GetText(), w.ns.L.CURRENT_XP:format("900"))
    equal(xp.requiredXPText:GetText(), w.ns.L.TOTAL_XP:format("1,000"))
end)

test("rested bar shows actual bonus XP and caps its segment at the next level", function()
    local w = Mock.New():Load():Start()
    local xp = w.ns.UI.windows.xp
    equal(xp.restedBar:IsShown(), false)
    equal(xp.restedText:GetText(), "")
    w.restedXP = 800
    w:Fire("UPDATE_EXHAUSTION")
    equal(w.ns.API.GetRestedBonusXP(), 400)
    equal(xp.restedBar:IsShown(), true)
    equal(xp.restedBar.point[2], xp.bar)
    equal(xp.restedBar.point[4], 0.9 * xp.bar:GetWidth())
    assert(math.abs(xp.restedBar.width - 0.1 * xp.bar:GetWidth()) < 0.001)
    equal(xp.restedText:GetText(), w.ns.L.RESTED_BONUS:format("400"))
    w.restedXP = nil
    w:Fire("UPDATE_EXHAUSTION")
    equal(xp.restedBar:IsShown(), false)
    equal(xp.restedText:GetText(), "")
end)

test("rested bonus API rejects secret and malformed values", function()
    local w = Mock.New():Load():Start()
    equal(w.ns.API.GetRestedBonusXP(), nil)
    w.restedXP = 101
    equal(w.ns.API.GetRestedBonusXP(), 50)
    w.secret = 101; w.restedXP = w.secret
    equal(w.ns.API.GetRestedBonusXP(), nil)
    w.secret = nil; w.restedXP = math.huge
    equal(w.ns.API.GetRestedBonusXP(), nil)
end)

test("disabled statistics windows remain uncreated until first shown", function()
    local saved = populated(); saved.settings.showGoldFrame = false
    local w = Mock.New(saved):Load():Start(true)
    equal(next(w.ns.UI.windows), nil)
    w.ns.Commands.Route("xp")
    assert(w.ns.UI.windows.xp)
    equal(w.ns.UI.windows.gold, nil)
end)

test("a single UI clock ticker stops when both frames are hidden", function()
    local w = Mock.New():Load():Start()
    local function activeTickers()
        local count = 0
        for _, timer in ipairs(w.timers) do
            if not timer.cancelled and not timer.once then count = count + 1 end
        end
        return count
    end
    equal(activeTickers(), 1)
    w.ns.Commands.Route("toggle"); equal(activeTickers(), 0)
    w.ns.Commands.Route("toggle"); equal(activeTickers(), 1)
    w.ns.Commands.Route("toggle"); equal(activeTickers(), 0)
end)

test("clock tick updates durations without rerendering static gold fields", function()
    local w = Mock.New():Load():Start()
    local label = w.ns.UI.windows.gold.sessionCashValue
    local oldSetText, count = label.SetText, 0
    label.SetText = function(self, text)
        count = count + 1; oldSetText(self, text)
    end
    w:Tick(1)
    equal(count, 0)
end)

test("settings register three pages with controls built only on show", function()
    local w = Mock.New():Load():Start()
    equal(#w.categories, 3)
    for _, category in ipairs(w.categories) do equal(category.panel.controls, nil) end
    w.ns.UI:OpenOptions()
    equal(w.openedCategory, 1)
    equal(#w.categories[1].panel.controls, 6)
    for index = 2, 3 do
        local page = w.categories[index].panel
        page:Show()
        equal(#page.controls, 4)
    end
end)

test("combat blocks opening options and defers registration", function()
    local w = Mock.New():Load()
    w.combat = true; w:Start()
    equal(#w.categories, 0)
    w.ns.UI:OpenOptions()
    equal(w.openedCategory, nil)
    w.combat = false; w:Fire("PLAYER_REGEN_ENABLED")
    equal(#w.categories, 3)
    equal(w.openedCategory, nil) -- never unexpectedly open the UI when combat ends
    w.ns.UI:OpenOptions(); equal(w.openedCategory, 1)
end)

test("sliders clamp values and do not write when merely synchronized", function()
    local w = Mock.New():Load():Start()
    local page = w.categories[2].panel
    local count = 0
    w.ns:RegisterCallback("SETTINGS_CHANGED", function() count = count + 1 end)
    page:Show(); equal(count, 0)
    local width = page.controls[1]
    width:SetValue(480)
    equal(w.env.XPGoldDB.settings.xpFrameWidth, 480)
    equal(count, 1)
    width.sync(); equal(count, 1)
end)

test("checkboxes synchronize after slash-command changes", function()
    local w = Mock.New():Load():Start()
    w.ns.UI:OpenOptions()
    local showXP = w.categories[1].panel.controls[3]
    equal(showXP:GetChecked(), true)
    w.ns.Commands.Route("xp")
    equal(showXP:GetChecked(), false)
    equal(w.ns.UI.windows.xp:IsShown(), false)
end)

test("100 percent background transparency leaves text visible", function()
    local w = Mock.New():Load():Start()
    w.ns:SetSetting("goldFrameTransparency", 100)
    equal(w.ns.UI.windows.gold.background.alpha, 0)
    equal(w.ns.UI.windows.gold.sessionCashValue.alpha, nil)
end)

test("minimap position uses radius 104 and persists drag and visibility", function()
    local w = Mock.New():Load():Start()
    local button = w.ns.UI.MinimapButton
    equal(button.parent, w.env.Minimap)
    local _, _, _, x, y = button:GetPoint()
    assert(math.abs(math.sqrt(x * x + y * y) - 104) < 0.0001)
    button.scripts.OnDragStart(button)
    button.scripts.OnUpdate(button)
    button.scripts.OnDragStop(button)
    equal(w.env.XPGoldDB.settings.minimapAngle, 0)
    equal(button.scripts.OnUpdate, nil)
    w.ns:SetSetting("hideMinimapButton", true)
    equal(button:IsShown(), false)
end)

test("minimap clicks toggle both frames and settings without frame close buttons", function()
    local w = Mock.New():Load():Start()
    local button = w.ns.UI.MinimapButton
    local gold, xp = w.ns.UI.windows.gold, w.ns.UI.windows.xp
    equal(gold.closeButton, nil); equal(xp.closeButton, nil)
    button.scripts.OnClick(button, "LeftButton")
    equal(gold:IsShown(), false); equal(xp:IsShown(), false)
    button.scripts.OnClick(button, "LeftButton")
    equal(gold:IsShown(), true); equal(xp:IsShown(), true)
    button.scripts.OnClick(button, "RightButton")
    equal(w.env.SettingsPanel:IsShown(), true)
    button.scripts.OnClick(button, "RightButton")
    equal(w.env.SettingsPanel:IsShown(), false)
end)

test("goldframe context menu resets the farm session and opens settings", function()
    local w = Mock.New():Load():Start()
    local gold = w.ns.UI.windows.gold
    local itemID, link = 1005, "|Hitem:1005:0|h[Menu ore]|h"
    w.items[itemID] = { name = "Menu ore", link = link, sellPrice = 80 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    gold.scripts.OnMouseUp(gold, "RightButton")
    equal(#w.contextMenu.buttons, 2)
    equal(w.contextMenu.buttons[1].text, w.ns.L.RESET_GOLD)
    equal(w.contextMenu.buttons[2].text, w.ns.L.OPEN_SETTINGS)
    w.contextMenu.buttons[1].callback()
    equal(w.env.XPGoldDB.session.itemValueCopper, 0)
    equal(w.env.XPGoldDB.totals.itemValueCopper, 80)
    equal(gold.resetButton, nil)
    gold.scripts.OnMouseUp(gold, "RightButton")
    w.contextMenu.buttons[2].callback()
    equal(w.openedCategory, 1)
end)

test("all legacy slash aliases share the central router", function()
    local w = Mock.New():Load():Start()
    local slash = w.env.SlashCmdList
    slash.XPGOLDTRACKERXP(); equal(w.ns.UI.windows.xp:IsShown(), false)
    slash.XPGOLDTRACKERGOLD(""); equal(w.ns.UI.windows.gold:IsShown(), false)
    slash.XPGOLDTRACKEROPTIONS(); equal(w.openedCategory, 1)
    w.money = 1300; slash.XPGOLDTRACKERGOLD("reset")
    equal(w.env.XPGoldDB.session.moneyCopper, 0)
    equal(w.env.XPGoldDB.totals.moneyCopper, 300)
end)

test("new and legacy slash aliases have distinct registered names", function()
    local w = Mock.New():Load():Start()
    equal(w.env.SLASH_XPGOLDTRACKER1, "/xgt")
    equal(w.env.SLASH_XPGOLDTRACKER2, "/xgg")
    equal(w.env.SLASH_XPGOLDTRACKEROPTIONS1, "/xgto")
    equal(w.env.SLASH_XPGOLDTRACKEROPTIONS2, "/xggo")
    equal(w.env.SLASH_XPGOLDTRACKERXP1, "/xgtxp")
    equal(w.env.SLASH_XPGOLDTRACKERXP2, "/xggxp")
    equal(w.env.SLASH_XPGOLDTRACKERGOLD1, "/xgtgold")
    equal(w.env.SLASH_XPGOLDTRACKERGOLD2, "/xgggold")
    w.env.SlashCmdList.XPGOLDTRACKER("toggle")
    equal(w.ns.UI.windows.xp:IsShown(), false)
    w.env.SlashCmdList.XPGOLDTRACKER("toggle")
    equal(w.ns.UI.windows.xp:IsShown(), true)
end)

test("renamed addon preserves migrated legacy character data", function()
    -- Simulates WoW loading the original XPGoldDB from the copied file.
    local saved = populated()
    local w = Mock.New(saved):Load()
    w:Fire("ADDON_LOADED", "XPGoldGained")
    equal(w.ns.Database.IsReady(), false)
    w:Start(true)
    equal(w.env.XPGoldDB, saved)
    equal(saved.totals.moneyCopper, 6000)
    equal(saved.session.xp, 800)
    equal(saved.settings.showXPFrame, false)
    equal(saved.framePositions.gold.offsetX, 12)
    equal(w.ns.name, "XPGoldTracker")
    equal(w.categories[1].name, "XPGoldTracker")
end)

test("runtime creates no named-frame or addon-namespace globals", function()
    local w = Mock.New():Load():Start()
    equal(w.env.XPGoldTracker, nil)
    for _, frame in ipairs(w.frames) do
        if frame ~= w.env.UIParent and frame ~= w.env.Minimap and frame ~= w.env.GameTooltip
            and frame ~= w.env.SettingsPanel then
            equal(frame.name, nil)
        end
    end
end)

test("XP progress stays current while session XP tracking is disabled", function()
    local w = Mock.New():Load():Start()
    w.ns:SetSetting("enableXPTracking", false)
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.env.XPGoldDB.session.xp, 0)
    equal(w.ns.UI.windows.xp.bar:GetValue(), 0.95)
end)

test("unavailable XP clears stale progress without recording a false delta", function()
    local w = Mock.New():Load():Start()
    w.xp = nil; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.ns.UI.windows.xp.bar:GetValue(), 0)
    equal(w.env.XPGoldDB.session.xp, 0)
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.ns.UI.windows.xp.bar:GetValue(), 0.95)
    equal(w.env.XPGoldDB.session.xp, 0)
end)

test("an unavailable player level is never interpreted as a level-zero baseline", function()
    local w = Mock.New():Load()
    w.level = 0
    w:Start()
    equal(w.ns.API.GetUnitLevel(), nil)
    w.level = 10; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.env.XPGoldDB.session.xp, 0)
    equal(w.env.XPGoldDB.session.xpIncomplete, false)
end)

io.write(string.format("\n%d passed, %d failed (%s)\n", passed, failed, _VERSION))
if failed > 0 then error("Regression tests failed") end
