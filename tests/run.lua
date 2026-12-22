-- Standalone test APIs are not part of the WoW runtime annotations.
---@diagnostic disable: duplicate-set-field
---@diagnostic disable-next-line: undefined-global
local io, dofile = io, dofile
local Mock = dofile("tests/support/wow.lua")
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

local function installCore(world)
    local core = { adapters = {} }
    function core:IsInitialized() return true end
    function core:RegisterAddon(name, adapter)
        self.adapters[name] = adapter
        return true, "registered"
    end
    world.env.RHToolsCore = core
    return core
end

test("standalone tracking does not create export metadata", function()
    local w = Mock.New():Load():Start()
    w.money = 1200; w:Fire("PLAYER_MONEY")
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w:Data().totals.moneyCopper, 200)
    equal(w:Data().totals.xp, 50)
    equal(w:Data().exportIdentity, nil)
end)

test("RHTools adapter exports isolated session and lifetime snapshots", function()
    local w = Mock.New()
    local core = installCore(w)
    w:Load():Start()
    w.money = 1250; w:Fire("PLAYER_MONEY")
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    w:Fire("TIME_PLAYED_MSG", 500, 60)
    w:Tick(5)
    local adapter = core.adapters.XPGoldTracker
    assert(adapter)
    equal(adapter:GetSchemaVersion(), 1)
    local data = assert(adapter:ExportData())
    equal(data.character.guid, w.guid)
    equal(data.character.name, "Tester")
    equal(data.currentXP.value, 950)
    equal(data.currentXP.maximum, 1000)
    equal(data.session.xp.gained, 50)
    equal(data.session.gold.moneyCopper, 250)
    equal(data.session.xp.elapsedSeconds, 5)
    equal(data.session.gold.elapsedSeconds, 5)
    equal(data.lifetime.xp, 50)
    equal(data.lifetime.moneyCopper, 250)
    equal(data.played.totalSeconds, 500)
    data.character.name = "changed"
    data.lifetime.xp = 999
    equal(w:Data().character.name, "Tester")
    equal(w:Data().totals.xp, 50)
    local again = assert(adapter:ExportData())
    equal(again.session.xp.id, data.session.xp.id)
    equal(again.session.gold.id, data.session.gold.id)
end)

test("export IDs survive reload and distinguish resets in the same second", function()
    local w = Mock.New()
    local core = installCore(w)
    w:Load():Start()
    local before = assert(core.adapters.XPGoldTracker:ExportData())
    w.ns:ResetGoldSession()
    local reset = assert(core.adapters.XPGoldTracker:ExportData())
    equal(reset.session.xp.id, before.session.xp.id)
    assert(reset.session.gold.id ~= before.session.gold.id)
    equal(reset.session.gold.startedAt, before.session.gold.startedAt)
    local reload = Mock.New(w:Data())
    local reloadCore = installCore(reload)
    reload:Load():Start(true)
    local restored = assert(reloadCore.adapters.XPGoldTracker:ExportData())
    equal(restored.session.xp.id, reset.session.xp.id)
    equal(restored.session.gold.id, reset.session.gold.id)
    reload.ns.Database.ResetSession()
    local nextSession = assert(reloadCore.adapters.XPGoldTracker:ExportData())
    assert(nextSession.session.xp.id ~= restored.session.xp.id)
    assert(nextSession.session.gold.id ~= restored.session.gold.id)
end)

test("export IDs remain distinct at large sequence values and fail closed at exhaustion", function()
    local w = Mock.New()
    local core = installCore(w)
    w:Load():Start()
    local adapter = core.adapters.XPGoldTracker
    assert(adapter:ExportData())
    local identity = w:Data().exportIdentity
    identity.sequence, identity.xp, identity.gold = 100000000000001, 100000000000000, 100000000000001
    local before = assert(adapter:ExportData())
    w.ns:ResetGoldSession()
    local after = assert(adapter:ExportData())
    assert(after.session.gold.id ~= before.session.gold.id)
    identity.sequence = 9007199254740991
    w.ns:ResetGoldSession()
    local result, reason = adapter:ExportData()
    equal(result, nil); equal(reason, "Invalid export identity")
end)

test("export recognizes sessions reset by an older addon version", function()
    local w = Mock.New()
    local core = installCore(w)
    w:Load():Start()
    local adapter = core.adapters.XPGoldTracker
    local before = assert(adapter:ExportData())
    w:Data().session.startedAt = w.now + 1
    w:Data().session.goldStartedAt = w.now + 1
    local after = assert(adapter:ExportData())
    assert(after.session.xp.id ~= before.session.xp.id)
    assert(after.session.gold.id ~= before.session.gold.id)
    local again = assert(adapter:ExportData())
    equal(again.session.xp.id, after.session.xp.id)
    equal(again.session.gold.id, after.session.gold.id)
end)

test("optional export preserves existing SavedVariables and rejects future schemas", function()
    local saved = {
        schemaVersion = 9, character = { guid = "Player-1-00000001" },
        totals = { xp = 500, moneyCopper = 600 }, session = { xp = 100, moneyCopper = 200 },
        settings = { showXPFrame = false },
    }
    local w = Mock.New(saved)
    local core = installCore(w)
    w:Load():Start(true)
    local data = assert(core.adapters.XPGoldTracker:ExportData())
    equal(w:Data(), saved)
    equal(saved.schemaVersion, 10)
    equal(saved.settings.showXPFrame, false)
    equal(data.lifetime.xp, 500); equal(data.lifetime.moneyCopper, 600)
    equal(data.session.xp.gained, 100); equal(data.session.gold.moneyCopper, 200)
    local future = { schemaVersion = 99, totals = { xp = 1000 } }
    local newer = Mock.New(future)
    local newerCore = installCore(newer)
    newer:Load():Start(true)
    equal(newerCore.adapters.XPGoldTracker, nil)
    equal(future.schemaVersion, 99); equal(future.totals.xp, 1000)
    equal(future.exportIdentity, nil)
end)

test("all imports are rejected without changing existing data", function()
    local w = Mock.New()
    local core = installCore(w)
    w:Load():Start()
    w.money = 1300; w:Fire("PLAYER_MONEY")
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    local adapter = core.adapters.XPGoldTracker
    local data = assert(adapter:ExportData())
    for _ = 1, 2 do
        local valid, reason = adapter:ValidateImport(data)
        equal(valid, false); equal(reason, "XPGoldTracker is export-only")
        equal(adapter:ImportData(data), false)
    end
    local valid, reason = adapter:ValidateImport("invalid")
    equal(valid, false); equal(reason, "Invalid import data")
    valid, reason = adapter:ValidateImport({ schemaVersion = 2 })
    equal(valid, false); equal(reason, "Unsupported export schema version")
    equal(adapter:ImportData({ schemaVersion = 2 }), false)
    equal(w:Data().totals.moneyCopper, 300)
    equal(w:Data().totals.xp, 50)
    equal(w:Data().session.moneyCopper, 300)
    equal(w:Data().session.xp, 50)
end)

test("late RHTools registration and invalid core are handled explicitly", function()
    local w = Mock.New():Load():Start()
    local core = installCore(w)
    w:Fire("ADDON_LOADED", "RHToolsCore")
    w:Tick(0)
    assert(core.adapters.XPGoldTracker)
    local broken = Mock.New()
    broken.env.RHToolsCore = { IsInitialized = function() end, RegisterAddon = function() end }
    broken:Load():Start()
    local found = false
    for _, message in ipairs(broken.messages) do
        if message:find("RHToolsCore adapter registration failed", 1, true) then found = true end
    end
    equal(found, true)
    equal(broken.ns.Database.IsReady(), true)
end)

test("late core registration waits for the character database", function()
    local w = Mock.New()
    w.guid = nil
    w:Load():Start()
    local core = installCore(w)
    w:Fire("ADDON_LOADED", "RHToolsCore")
    w:Tick(0)
    equal(core.adapters.XPGoldTracker, nil)
    w.guid = "Player-1-00000001"
    w:Tick(5)
    local adapter = assert(core.adapters.XPGoldTracker)
    equal(adapter:ExportData().character.guid, w.guid)
end)

test("core registration errors leave standalone tracking operational", function()
    local w = Mock.New()
    w.env.RHToolsCore = {
        IsInitialized = function() return true end,
        RegisterAddon = function() return false, "registration rejected" end,
    }
    w:Load():Start()
    local found = false
    for _, message in ipairs(w.messages) do
        if message:find("registration rejected", 1, true) then found = true end
    end
    equal(found, true)
    w.money = 1100; w:Fire("PLAYER_MONEY")
    equal(w:Data().totals.moneyCopper, 100)
end)

test("export refuses missing or conflicting character identity and invalid metadata", function()
    local w = Mock.New()
    local core = installCore(w)
    w.guid = nil
    w:Load():Start()
    equal(core.adapters.XPGoldTracker, nil)
    equal(w.env.XPGoldTrackerDB, nil)
    w.guid = "Player-1-00000001"
    w:Tick(5)
    local adapter = assert(core.adapters.XPGoldTracker)
    assert(adapter:ExportData())
    w:Data().character.identityConflict = true
    equal(adapter:ExportData(), nil)
    w:Data().character.identityConflict = nil
    w:Data().exportIdentity.sequence = 0
    local data, reason = adapter:ExportData()
    equal(data, nil); equal(reason, "Invalid export identity")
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

test("module event registration follows saved settings and toggles", function()
    local w = Mock.New({ settings = { enableXPTracking = false, enableGoldTracking = false } }):Load():Start(true)
    local xp = { "PLAYER_XP_UPDATE", "CHAT_MSG_COMBAT_XP_GAIN", "PLAYER_LEVEL_UP" }
    local gold = { "PLAYER_MONEY", "CHAT_MSG_LOOT", "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED" }
    local function registered(event)
        for _, frame in ipairs(w.frames) do if frame.events[event] then return true end end
        return false
    end
    for _, event in ipairs(xp) do equal(registered(event), false) end
    for _, event in ipairs(gold) do equal(registered(event), false) end
    w.ns:SetSetting("enableXPTracking", true)
    w.ns:SetSetting("enableGoldTracking", true)
    for _, event in ipairs(xp) do equal(registered(event), true) end
    for _, event in ipairs(gold) do equal(registered(event), true) end
    w.ns:SetSetting("enableXPTracking", false)
    w.ns:SetSetting("enableGoldTracking", false)
    for _, event in ipairs(xp) do equal(registered(event), false) end
    for _, event in ipairs(gold) do equal(registered(event), false) end
end)

test("tracking clocks and hourly rates pause separately across reload and reset", function()
    local w = Mock.New():Load():Start()
    local xp, gold = w.ns.UI.windows.xp, w.ns.UI.windows.gold
    equal(gold.sessionRateValue:GetText(), "-")
    equal(xp.levelText:GetText(), "Level 10 (- XP/h)")
    equal(xp.rateText, nil)
    w.money = 1100; w:Fire("PLAYER_MONEY")
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    w:Tick(5)
    equal(gold.sessionRateValue:GetText(), w.ns.Utils.Currency(72000) .. "/h")
    equal(xp.levelText:GetText(), "Level 10 (36,000 XP/h)")
    w:Tick(5)
    equal(xp.levelText:GetText(), "Level 10 (18,000 XP/h)")
    w.ns:SetSetting("enableGoldTracking", false)
    w:Tick(10)
    equal(w.ns:GetSnapshot().goldElapsed, 10)
    equal(w.ns:GetSnapshot().xpElapsed, 20)
    w.ns:SetSetting("enableXPTracking", false)
    local reload = Mock.New(w:Data()):Load()
    reload.now = w.now + 10
    reload:Start(true)
    equal(reload.ns:GetSnapshot().goldElapsed, 10)
    equal(reload.ns:GetSnapshot().xpElapsed, 20)
    reload.ns:SetSetting("enableGoldTracking", true)
    reload.ns:SetSetting("enableXPTracking", true)
    reload:Tick(5)
    equal(reload.ns:GetSnapshot().goldElapsed, 15)
    equal(reload.ns:GetSnapshot().xpElapsed, 25)
    reload.ns:ResetGoldSession()
    equal(reload.ns:GetSnapshot().goldElapsed, 0)
    equal(reload.ns:GetSnapshot().xpElapsed, 25)
end)

test("XP rate stays beside the level in German and fits narrow frames", function()
    local w = Mock.New(nil, { locale = "deDE" }):Load():Start()
    w.ns:SetSetting("xpFrameWidth", 300)
    w.ns:SetSetting("xpFontSize", 20)
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    w:Tick(5)
    local level = w.ns.UI.windows.xp.levelText
    equal(level:GetText(), "Stufe 10 (36.000 EP/h)")
    assert(level:GetUnboundedStringWidth() <= level:GetWidth())
    assert(select(2, level:GetFont()) < 20)
end)

test("market valuation uses conservative prices and vendor floors", function()
    local w = Mock.New(nil, { installedAddons = { Auctionator = true, TradeSkillMaster = true } }):Load():Start()
    local id = 1900
    w.items[id] = { name = "Item", link = "|Hitem:1900:0|h[Item]|h", quality = 2, sellPrice = 50 }
    local auction, tsm = 300, 200
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function(addon, link)
        equal(addon, "XPGoldTracker"); equal(link, w.items[id].link); return auction
    end } } }
    w.env.TSM_API = {
        ToItemString = function() return "i:1900" end,
        GetCustomPriceValue = function(source, item)
            equal(source, "DBRegionMarketAvg"); equal(item, "i:1900"); return tsm
        end,
    }
    equal(w.ns.API.GetItemDetails(id), 200)
    auction = 20; equal(w.ns.API.GetItemDetails(id), 50)
    auction = nil; equal(w.ns.API.GetItemDetails(id), 200)
    tsm = 0; equal(w.ns.API.GetItemDetails(id), 50)
    auction, tsm = 300, 200
    w.items[id].quality = 0; equal(w.ns.API.GetItemDetails(id), 50)
    w.items[id].quality, w.items[id].bindType = 2, 1
    equal(w.ns.API.GetItemDetails(id), 50)
    w.items[id].bindType = 4; equal(w.ns.API.GetItemDetails(id), 50)
    w.items[id].bindType = 2
    w.env.NUM_BAG_SLOTS = 0
    w.env.C_Container = { GetContainerNumSlots = function() return 1 end,
        GetContainerItemID = function() return id end }
    w.env.ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
    w.env.C_Item.IsBound = function() return true end
    equal(w.ns.API.GetItemDetails(id), 50)
    w.env.C_Item.IsBound = function() return false end
    equal(w.ns.API.GetItemDetails(id), 200)
    w.secret = 300
    equal(w.ns.API.GetItemDetails(id), 200)
end)

test("batched item revaluation matches sequential updates, including invalid products", function()
    local function prepare()
        local w = Mock.New():Load():Start()
        local db = w.ns.Database
        db.AddItemLoot(1901, 2, 50, 2, 20)
        db.AddItemLoot(1902, 3, nil, nil, nil)
        db.AddItemLoot(1903, 2, 10, 3, 5)
        w.ns:SetGoldSessionRunning(false)
        db.AddItemLoot(1904, 1, 40, 2, 10)
        return w
    end
    local sequential, batch = prepare(), prepare()
    local updates = {
        { itemID = 1901, price = 70, quality = 4, vendorPrice = 30 },
        { itemID = 1902, price = 0, quality = 1, vendorPrice = 0 },
        { itemID = 1903, price = 9007199254740991, quality = 7 },
        { itemID = 1904, price = 80, quality = 2, vendorPrice = 20 },
        { itemID = 1901, price = 90, quality = 3 },
        { itemID = 9999, price = 10, quality = 3 },
    }
    local expectedChanged = false
    for _, update in ipairs(updates) do
        if update.price ~= nil and sequential.ns.Database.SetItemPrice(update.itemID, update.price, update.vendorPrice) then
            expectedChanged = true
        end
        if update.quality ~= nil and sequential.ns.Database.ResolveItemQuality(update.itemID, update.quality) then
            expectedChanged = true
        end
    end
    equal(batch.ns.Database.SetItemValuations(updates), expectedChanged)
    for _, name in ipairs({ "session", "totals" }) do
        local left, right = sequential.ns.Database, batch.ns.Database
        equal(left.GetData(name, "itemValueCopper"), right.GetData(name, "itemValueCopper"))
        for _, field in ipairs({ "itemQualityValues", "itemHeldQualityCounts" }) do
            for _, quality in ipairs({ "unknown", 0, 1, 2, 3, 4, 5, 6, 7 }) do
                equal(left.GetData(name, field)[quality], right.GetData(name, field)[quality])
            end
        end
        for id = 1901, 1904 do
            local a, b = { left.GetTrackedItem(name, id) }, { right.GetTrackedItem(name, id) }
            for index = 1, 5 do equal(a[index], b[index]) end
        end
    end
    equal(batch.ns.Database.GetData("session", "itemQualityCounts")[1], 3)
    equal(batch.ns.Database.SetItemValuations({ { itemID = 1901, price = 90, quality = 3 } }), true)
end)

test("pending item resolution updates available items and requests unavailable data", function()
    local w = Mock.New():Load():Start()
    w.ns.Database.AddItemLoot(1911, 2, nil, nil, nil)
    w.ns.Database.AddItemLoot(1912, 1, nil, nil, nil)
    w.items[1911] = { name = "Ore", link = "|Hitem:1911:0|h[Ore]|h", quality = 2, sellPrice = 25 }
    w.ns.Tracking.RequestPendingItemData()
    equal(w.ns:GetSnapshot().sessionItemValue, 50)
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 50)
    equal(w.ns.Database.GetData("session", "itemQualityCounts")[2], 2)
    equal(w.ns.Database.GetData("session", "itemQualityCounts").unknown, 1)
    equal(w.itemRequests[#w.itemRequests], 1912)
end)

test("vendor reconciliation uses vendor proceeds when holdings use market value", function()
    local w = Mock.New(nil, { installedAddons = { Auctionator = true } }):Load():Start()
    local id, link = 1901, "|Hitem:1901:0|h[Ore]|h"
    w.items[id] = { name = "Ore", link = link, quality = 2, sellPrice = 50 }
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 300 end } } }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 600)
    w.itemCounts[id] = 2; w:Fire("BAG_UPDATE_DELAYED"); w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 1; w.money = 1050
    w:Fire("BAG_UPDATE_DELAYED"); w:Fire("PLAYER_MONEY"); w:Tick(0)
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 300)
    equal(w.ns:GetSnapshot().sessionGoldTotal, 350)
end)

test("vendor sale replaces the market estimate with the actual proceeds", function()
    local w = Mock.New(nil, { installedAddons = { Auctionator = true } }):Load():Start()
    local id, link = 1909, "|Hitem:1909:0|h[Ore]|h"
    w.items[id] = { name = "Ore", link = link, quality = 2, sellPrice = 80000 }
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 100000 end } } }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w.ns:GetSnapshot().sessionItemValue, 100000)
    equal(w.ns:GetSnapshot().sessionGoldTotal, 100000)
    w.itemCounts[id] = 1; w:Fire("BAG_UPDATE_DELAYED"); w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 0; w.money = 81000
    w:Fire("BAG_UPDATE_DELAYED"); w:Fire("PLAYER_MONEY"); w:Tick(0)
    equal(w.ns:GetSnapshot().sessionItemValue, 0)
    equal(w.ns:GetSnapshot().sessionGold, 80000)
    equal(w.ns:GetSnapshot().sessionGoldTotal, 80000)
end)

test("bag updates revalue newly looted bound items at vendor price", function()
    local w = Mock.New(nil, { installedAddons = { Auctionator = true } }):Load():Start()
    local id, link = 1902, "|Hitem:1902:0|h[Bound]|h"
    w.items[id] = { name = "Bound", link = link, quality = 2, sellPrice = 40, bindType = 2 }
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 200 end } } }
    local bagCount = 0
    w.env.NUM_BAG_SLOTS = 0
    w.env.C_Container = { GetContainerNumSlots = function() return bagCount end,
        GetContainerItemID = function() return id end }
    w.env.ItemLocation = { CreateFromBagAndSlot = function() return {} end }
    w.env.C_Item.IsBound = function() return true end
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 200)
    bagCount = 1; w:Fire("BAG_UPDATE_DELAYED")
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 40)
    equal(w.ns:GetSnapshot().sessionItemValue, 40)
end)

test("pricing checkboxes follow installation and preserve user selections", function()
    local installed = { Auctionator = true }
    local w = Mock.New(nil, { installedAddons = installed }):Load():Start()
    local page = w.categories[3].panel
    page:Show()
    local auction, tsm = page.controls[3], page.controls[4]
    equal(auction.enabled, true); equal(auction:GetChecked(), true)
    equal(tsm.enabled, false); equal(tsm:GetChecked(), false)
    auction:SetChecked(false); auction.scripts.OnClick(auction)
    equal(w:Data().settings.useAuctionator, false)
    tsm:SetChecked(true); tsm.scripts.OnClick(tsm)
    equal(w:Data().settings.useTSM, true)
    local saved = w:Data()
    local removed = Mock.New(saved):Load():Start(true)
    removed.categories[3].panel:Show()
    equal(removed.categories[3].panel.controls[3].enabled, false)
    equal(removed.categories[3].panel.controls[3]:GetChecked(), false)
    local reinstalled = Mock.New(saved, {
        installedAddons = { Auctionator = true, TradeSkillMaster = true },
    }):Load():Start(true)
    reinstalled.categories[3].panel:Show()
    equal(reinstalled.categories[3].panel.controls[3]:GetChecked(), false)
    equal(reinstalled.categories[3].panel.controls[4]:GetChecked(), true)
end)

test("pricing choices revalue holdings and never call disabled sources", function()
    local w = Mock.New(nil, { installedAddons = { Auctionator = true, TradeSkillMaster = true } }):Load():Start()
    local id, link = 1903, "|Hitem:1903:0|h[Ore]|h"
    local auctionCalls, tsmCalls = 0, 0
    w.items[id] = { name = "Ore", link = link, quality = 2, sellPrice = 50 }
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function()
        auctionCalls = auctionCalls + 1; return 300
    end } } }
    w.env.TSM_API = { ToItemString = function() return "i:1903" end,
        GetCustomPriceValue = function() tsmCalls = tsmCalls + 1; return 200 end }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    equal(w.ns:GetSnapshot().sessionItemValue, 400)
    w.ns:SetSetting("useTSM", false)
    equal(w.ns:GetSnapshot().sessionItemValue, 600)
    local previousTSM = tsmCalls
    equal(w.ns.API.GetItemDetails(id), 300)
    equal(tsmCalls, previousTSM)
    w.ns:SetSetting("useAuctionator", false)
    equal(w.ns:GetSnapshot().sessionItemValue, 100)
    local previousAuction = auctionCalls
    equal(w.ns.API.GetItemDetails(id), 50)
    equal(auctionCalls, previousAuction); equal(tsmCalls, previousTSM)
    w.ns:SetSetting("useTSM", true)
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 400)
    w.itemCounts[id] = 2; w:Fire("BAG_UPDATE_DELAYED"); w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 1; w.money = 1050
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(w.ns:GetSnapshot().sessionItemValue, 200)
    equal(w.ns:GetSnapshot().sessionGoldTotal, 250)
end)

test("quality price menus select multiple sources and revalue tracked items", function()
    local options = { installedAddons = { Auctionator = true, TradeSkillMaster = true } }
    local w = Mock.New(nil, options):Load():Start()
    local id, link = 1906, "|Hitem:1906:0|h[Ore]|h"
    local prices = { DBRegionMarketAvg = 200, DBMarket = 250, Destroy = 75, DBMinBuyout = 40 }
    w.items[id] = { name = "Ore", link = link, quality = 2, sellPrice = 50 }
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 300 end } } }
    w.env.TSM_API = { ToItemString = function() return "i:1906" end,
        GetCustomPriceValue = function(source) return prices[source] end }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    equal(w.ns:GetSnapshot().sessionItemValue, 400)
    local gold = w.ns.UI.windows.gold
    gold.scripts.OnMouseUp(gold, "RightButton")
    local priceMenu = w.contextMenu.buttons[5]
    equal(#priceMenu.buttons, 6)
    local group = priceMenu.buttons[3]
    equal(group.text, "|cff1eff00Uncommon|r")
    equal(#group.checkboxes, 10)
    equal(group.checkboxes[1].text, w.ns.L.VENDOR_PRICE)
    equal(group.checkboxes[2].text, "Auctionator: Market Value")
    equal(group.checkboxes[3].value, "goldPrice_q2_DBMarket")
    equal(group.checkboxes[4].value, "goldPrice_q2_DBMinBuyout")
    equal(group.checkboxes[5].value, "goldPrice_q2_Destroy")
    equal(group.checkboxes[6].value, "goldPrice_q2_DBRegionMarketAvg")
    local optionsByKey = {}
    for _, entry in ipairs(group.checkboxes) do
        if entry.value then optionsByKey[entry.value] = entry end
    end
    equal(group.checkboxes[1].isSelected(), true)
    equal(group.checkboxes[1].enabled, false)
    equal(priceMenu.buttons[1].checkboxes[2].enabled, false)
    local market = optionsByKey.goldPrice_q2_DBMarket
    local region = optionsByKey.goldPrice_q2_DBRegionMarketAvg
    local destroy = optionsByKey.goldPrice_q2_Destroy
    local minbuyout = optionsByKey.goldPrice_q2_DBMinBuyout
    assert(market and region and destroy and minbuyout)
    equal(market.text, "TSM: Market Value (DBMarket)")
    equal(destroy.text, "TSM: Destroy (Disenchant/Milling/Prospecting)")
    equal(market.enabled, true)
    market.onSelect(market.value)
    equal(w.ns:GetSnapshot().sessionItemValue, 400)
    destroy.onSelect(destroy.value)
    equal(w.ns:GetSnapshot().sessionItemValue, 150)
    minbuyout.onSelect(minbuyout.value)
    equal(w.ns:GetSnapshot().sessionItemValue, 100)
    destroy.onSelect(destroy.value); minbuyout.onSelect(minbuyout.value)
    region.onSelect(region.value)
    equal(w.ns:GetSnapshot().sessionItemValue, 500)
    prices.DBMarket = nil
    equal(w.ns.API.GetItemDetails(id), 300)
    w.env.Auctionator.API.v1.GetAuctionPriceByItemLink = function() return nil end
    equal(w.ns.API.GetItemDetails(id), 50)
    prices.DBMarket = 250
    w.items[1907] = { name = "Cloth", link = "|Hitem:1907:0|h[Cloth]|h", quality = 3, sellPrice = 50 }
    equal(w.ns.API.GetItemDetails(id), 250)
    equal(w.ns.API.GetItemDetails(1907), 200)
    w.ns:SetSetting("useTSM", false)
    gold.scripts.OnMouseUp(gold, "RightButton")
    equal(w.contextMenu.buttons[5].buttons[3].checkboxes[3].enabled, false)
    equal(w:Data().settings.goldPrice_q2_DBMarket, true)
    w.ns:SetSetting("useTSM", true)
    local reload = Mock.New(w:Data(), options):Load():Start(true)
    equal(reload.ns.Database.GetSetting("goldPrice_q2_DBMarket"), true)
    equal(reload.ns.Database.GetSetting("goldPrice_q2_DBRegionMarketAvg"), false)
    equal(reload.ns.Database.GetSetting("goldPrice_q3_DBRegionMarketAvg"), true)
    equal(reload.ns.Database.GetSetting("goldPrice_q3_DBMarket"), false)
end)

test("pricing menus disable unavailable addons and preserve the vendor fallback", function()
    local w = Mock.New():Load():Start()
    local gold = w.ns.UI.windows.gold
    gold.scripts.OnMouseUp(gold, "RightButton")
    local group = w.contextMenu.buttons[5].buttons[3]
    equal(group.checkboxes[1].isSelected(), true)
    for _, entry in ipairs(group.checkboxes) do equal(entry.enabled, false) end
end)

test("schema v6 migrates the chosen TSM source to every quality", function()
    local saved = { schemaVersion = 6, settings = { tsmPriceSource = "DBMarket" } }
    local w = Mock.New(saved):Load():Start(true)
    equal(saved.schemaVersion, 10)
    for quality = 0, 7 do
        local prefix = "goldPrice_q" .. quality .. "_"
        equal(w.ns.Database.GetSetting(prefix .. "DBMarket"), true)
        equal(w.ns.Database.GetSetting(prefix .. "DBRegionMarketAvg"), false)
    end
    local invalid = Mock.New({ schemaVersion = 6, settings = { tsmPriceSource = "invalid" } }):Load():Start(true)
    equal(invalid.ns.Database.GetSetting("goldPrice_q2_DBRegionMarketAvg"), true)
end)

test("missing pricing addon revalues saved holdings after reload", function()
    local w = Mock.New(nil, { installedAddons = { Auctionator = true } }):Load():Start()
    local id, link = 1904, "|Hitem:1904:0|h[Ore]|h"
    w.items[id] = { name = "Ore", link = link, quality = 2, sellPrice = 50 }
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 300 end } } }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    local reload = Mock.New(w:Data()):Load():Start(true)
    equal(reload.ns:GetSnapshot().sessionItemValue, 50)
    equal(reload.ns:GetSnapshot().sessionItemQualities[2], 50)
    equal(reload.itemRequests[1], id)
end)

test("missing addon APIs are not used even if a stale global exists", function()
    local w = Mock.New():Load():Start()
    local id = 1905
    local calls = 0
    w.items[id] = { name = "Ore", link = "|Hitem:1905:0|h[Ore]|h", quality = 2, sellPrice = 50 }
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function()
        calls = calls + 1; return 300
    end } } }
    equal(w.ns.API.GetItemDetails(id), 50)
    equal(calls, 0)
end)

test("disabled gold tracking never accumulates money", function()
    local w = Mock.New():Load():Start()
    w.ns.Database.SetSetting("enableGoldTracking", false)
    w.money = 1250
    w:Fire("PLAYER_MONEY")
    w:Tick(1)
    equal(w:Data().session.moneyCopper, 0)
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, "|Hitem:100:0|h[Test item]|h"))
    equal(w:Data().session.itemLootCount, 0)
end)

test("SavedVariables are untouched until the matching ADDON_LOADED", function()
    local w = Mock.New():Load()
    equal(w:Data(), nil)
    w:Fire("ADDON_LOADED", "OtherAddon")
    equal(w:Data(), nil)
    w:Fire("ADDON_LOADED", "XPGoldTracker")
    equal(w:Data().schemaVersion, 10)
end)

test("gold income and expenses are independent and samples idempotent", function()
    local w = Mock.New():Load():Start()
    w.money = 1250; w:Fire("PLAYER_MONEY"); w:Fire("PLAYER_MONEY")
    w.money = 1100; w:Fire("PLAYER_MONEY")
    equal(w:Data().session.moneyCopper, 250)
    equal(w:Data().session.moneySpentCopper, 150)
    equal(w:Data().totals.moneyCopper, 250)
end)

test("session total and hourly rate include expenses and can become negative", function()
    local w = Mock.New():Load()
    w.money = 200000
    w:Start()
    local gold = w.ns.UI.windows.gold
    w.money = 100000; w:Fire("PLAYER_MONEY")
    equal(w.ns:GetSnapshot().sessionGoldTotal, -100000)
    equal(gold.sessionTotalValue:GetText(), "-" .. w.ns.L.CURRENCY:format(10, 0, 0))
    equal(gold.sessionRateValue:GetText(), "-")
    w.money = 110000; w:Fire("PLAYER_MONEY")
    equal(w.ns:GetSnapshot().sessionGoldTotal, -90000)
    equal(gold.sessionTotalValue:GetText(), "-" .. w.ns.L.CURRENCY:format(9, 0, 0))
    local id, link = 1907, "|Hitem:1907:0|h[Ore]|h"
    w.items[id] = { name = "Ore", link = link, quality = 1, sellPrice = 20000 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w.ns:GetSnapshot().sessionGoldTotal, -70000)
    w:Tick(5)
    equal(gold.sessionRateValue:GetText(), "-" .. w.ns.L.CURRENCY:format(5040, 0, 0) .. "/h")
    w.ns:SetSetting("enableGoldTracking", false); w:Tick(10)
    equal(gold.sessionRateValue:GetText(), "-" .. w.ns.L.CURRENCY:format(5040, 0, 0) .. "/h")
    w.ns:SetSetting("enableGoldTracking", true)
    equal(w.ns:GetSnapshot().totalGoldTotal, -90000)
    local reload = Mock.New(w:Data()):Load()
    reload.money, reload.now = w.money, w.now
    reload:Start(true)
    equal(reload.ns:GetSnapshot().sessionGoldTotal, -70000)
    equal(reload.ns.UI.windows.gold.sessionTotalValue:GetText(), "-" .. reload.ns.L.CURRENCY:format(7, 0, 0))
    reload.money = 180000; reload:Fire("PLAYER_MONEY")
    equal(reload.ns:GetSnapshot().sessionGoldTotal, 0)
    equal(reload.ns.UI.windows.gold.sessionTotalValue:GetText(), reload.ns.L.CURRENCY:format(0, 0, 0))
    equal(reload.ns.UI.windows.gold.sessionRateValue:GetText(), reload.ns.L.CURRENCY:format(0, 0, 0) .. "/h")
    reload.money = 190000; reload:Fire("PLAYER_MONEY")
    equal(reload.ns:GetSnapshot().sessionGoldTotal, 10000)
    reload.ns:ResetGoldSession()
    equal(reload.ns:GetSnapshot().sessionGoldTotal, 0)
    equal(reload.ns.UI.windows.gold.sessionRateValue:GetText(), "-")
end)

test("lifetime total includes only cash income minus expenses, not auction item estimates", function()
    local w = Mock.New():Load()
    w.money = 200000
    w:Start()
    local id, link = 1908, "|Hitem:1908:0|h[Ore]|h"
    w.items[id] = { name = "Ore", link = link, quality = 1, sellPrice = 100000 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w.ns:GetSnapshot().sessionGoldTotal, 100000)
    equal(w.ns:GetSnapshot().totalGoldTotal, 0)
    w.money = 190000; w:Fire("PLAYER_MONEY")
    equal(w.ns:GetSnapshot().totalGoldTotal, -10000)
    equal(w.ns.UI.windows.gold.totalTotalValue:GetText(), "-" .. w.ns.L.CURRENCY:format(1, 0, 0))
    w.itemCounts[id] = 0; w:Fire("BAG_UPDATE_DELAYED")
    w.money = 340000; w:Fire("PLAYER_MONEY")
    equal(w.ns:GetSnapshot().totalGoldTotal, 140000)
    equal(w.ns.UI.windows.gold.totalCashValue:GetText(), w.ns.L.CURRENCY:format(15, 0, 0))
    equal(w.ns.UI.windows.gold.totalSpentValue:GetText(), w.ns.L.CURRENCY:format(1, 0, 0))
    equal(w.ns.UI.windows.gold.totalTotalValue:GetText(), w.ns.L.CURRENCY:format(14, 0, 0))
    local reload = Mock.New(w:Data()):Load()
    reload.money = w.money
    reload:Start(true)
    equal(reload.ns:GetSnapshot().totalGoldTotal, 140000)
    reload.ns:ResetGoldSession()
    equal(reload.ns:GetSnapshot().totalGoldTotal, 140000)
end)

test("localized loot counts and vendor value contribute to combined totals", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1001, "|Hitem:1001:0|h[Test ore]|h"
    w.items[itemID] = { name = "Test ore", link = link, sellPrice = 37 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 3))
    equal(w:Data().session.itemLootCount, 3)
    equal(w:Data().totals.itemLootCount, 3)
    equal(w:Data().session.itemValueCopper, 111)
    equal(w.ns:GetSnapshot().sessionGoldTotal, 111)
    equal(w.ns.UI.windows.gold.q1Label:GetText(), "|cffffffffCommon|r (3)")
    equal(w.ns.UI.windows.gold.q1Value:GetText(), w.ns.Utils.Currency(111))
    equal(w.ns.UI.windows.gold.sessionItemValueValue:GetText(), w.ns.Utils.Currency(111))
    equal(w.ns.UI.windows.gold.sessionTotalValue:GetText(), w.ns.Utils.Currency(111))
    equal(w.ns.UI.windows.gold.sessionCashLabel.point[1], "TOPLEFT")
    equal(w.ns.UI.windows.gold.sessionCashValue.point[1], "TOPRIGHT")
end)

test("currency denominations use distinct gold, silver, and copper colors", function()
    local w = Mock.New():Load():Start()
    equal(w.ns.Utils.Currency(123456), "|cffffd70012g|r |cffc7c7cf34s|r |cffeda55f56c|r")
    equal(w.ns.Utils.Currency(0), "|cffffd7000g|r |cffc7c7cf0s|r |cffeda55f0c|r")
    equal(w.ns.Utils.Currency(-101), "-|cffffd7000g|r |cffc7c7cf1s|r |cffeda55f1c|r")
    local german = Mock.New(nil, { locale = "deDE" }):Load():Start()
    equal(german.ns.Utils.Currency(123456), "|cffffd70012g|r |cffc7c7cf34s|r |cffeda55f56k|r")
    equal(german.ns.Utils.Currency(-123456), "-|cffffd70012g|r |cffc7c7cf34s|r |cffeda55f56k|r")
end)

test("uncached vendor price is loaded later for tracked remaining loot", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1002, "|Hitem:1002:0|h[Cached later]|h"
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    equal(w:Data().session.itemLootCount, 2)
    equal(w:Data().session.itemValueCopper, 0)
    equal(w.itemRequests[1], itemID)
    w.items[itemID] = { name = "Cached later", link = link, sellPrice = 25 }
    w:Fire("ITEM_DATA_LOAD_RESULT", itemID, true)
    equal(w:Data().session.itemValueCopper, 50)
end)

test("item data events ignore untracked items and process reentrant tracked loads once", function()
    local w = Mock.New(nil, { installedAddons = { Auctionator = true } }):Load():Start()
    local first, second, unrelated = 1011, 1012, 1013
    for _, id in ipairs({ first, second, unrelated }) do
        local link = "|Hitem:" .. id .. ":0|h[Item]|h"
        w.items[id] = { name = "Item", link = link, quality = 2, sellPrice = 10 }
        if id ~= unrelated then w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link)) end
    end
    local calls, marketAvailable = {}, false
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function(_, link)
        local id = tonumber(link:match("item:(%d+)"))
        calls[id] = (calls[id] or 0) + 1
        assert(calls[id] <= 4, "recursive price lookup")
        w:Fire("ITEM_DATA_LOAD_RESULT", id, true)
        if id == first then w:Fire("ITEM_DATA_LOAD_RESULT", second, true) end
        if id == second then w:Fire("ITEM_DATA_LOAD_RESULT", first, true) end
        if marketAvailable then return id == first and 100 or 200 end
    end } } }
    w:Fire("ITEM_DATA_LOAD_RESULT", unrelated, true)
    equal(calls[unrelated], nil)
    w:Fire("ITEM_DATA_LOAD_RESULT", first, true)
    equal(calls[first], 1)
    equal(calls[second], 1)
    equal(w.ns:GetSnapshot().sessionItemValue, 20)
    marketAvailable = true
    w:Fire("ITEM_DATA_LOAD_RESULT", first, true)
    equal(calls[first], 2)
    equal(calls[second], 2)
    equal(w.ns:GetSnapshot().sessionItemValue, 300)
end)

test("item load processing recovers after an error", function()
    local w = Mock.New():Load():Start()
    local id, link = 1014, "|Hitem:1014:0|h[Item]|h"
    w.items[id] = { name = "Item", link = link, quality = 2, sellPrice = 10 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    local setItemPrice = w.ns.Database.SetItemPrice
    w.ns.Database.SetItemPrice = function() error("item update failed") end
    local ok, err = pcall(w.Fire, w, "ITEM_DATA_LOAD_RESULT", id, true)
    equal(ok, false)
    assert(tostring(err):find("item update failed", 1, true))
    w.ns.Database.SetItemPrice = setItemPrice
    w.items[id].sellPrice = 20
    w:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(w.ns:GetSnapshot().sessionItemValue, 20)
end)

test("loot qualities display colored labels and remaining copper values", function()
    local w = Mock.New():Load():Start()
    for quality = 0, 7 do
        local id = 2000 + quality
        local link = "|Hitem:" .. id .. ":0|h[Item]|h"
        w.items[id] = { name = "Item", link = link, quality = quality, sellPrice = 2 }
        w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, quality + 1))
        equal(w.ns:GetSnapshot().sessionItemQualities[quality], (quality + 1) * 2)
    end
    local frame = w.ns.UI.windows.gold
    equal(frame.q0Label:GetText(), "|cff9d9d9dPoor|r (1)")
    equal(frame.q2Label:GetText(), "|cff1eff00Uncommon|r (3)")
    equal(frame.q3Value:GetText(), w.ns.Utils.Currency(8))
    equal(frame.q4Value:GetText(), w.ns.Utils.Currency(10))
    equal(frame.q6Label, nil); equal(frame.qualityLabels, nil)
    equal(frame.sessionItemsValue, nil); equal(frame.totalItemsValue, nil)
    equal(frame.q0Label.point[1], "TOPLEFT")
    equal(frame.q0Value.point[1], "TOPRIGHT")
    w.ns:SetSetting("goldFontSize", 20)
    equal(frame:GetHeight() >= 17 * 28 + 24, true)
end)

test("uncached item quality moves from unknown to the right category", function()
    local w = Mock.New():Load():Start()
    local id, link = 2101, "|Hitem:2101:0|h[Uncached]|h"
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 3))
    equal(w.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    w.items[id] = { name = "Uncached", link = link, quality = 3, sellPrice = 25 }
    w:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(w.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    equal(w.ns:GetSnapshot().sessionItemQualities[3], 75)
    w:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(w.ns:GetSnapshot().sessionItemQualities[3], 75)
    equal(w.ns.UI.windows.gold.q3Value:GetText(), w.ns.Utils.Currency(75))
end)

test("pending qualities survive reload and are cleared by farm reset", function()
    local w = Mock.New():Load():Start()
    local id, link = 2102, "|Hitem:2102:0|h[Pending]|h"
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    local saved = w:Data()
    local reloaded = Mock.New(saved):Load():Start(true)
    equal(reloaded.itemRequests[1], id)
    reloaded.items[id] = { name = "Pending", link = link, quality = 2, sellPrice = 10 }
    reloaded:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(reloaded.ns:GetSnapshot().sessionItemQualities[2], 20)
    reloaded.ns:ResetGoldSession()
    equal(reloaded.ns:GetSnapshot().sessionItemQualities[2], 0)
    equal(reloaded.ns:GetSnapshot().sessionItemQualityCounts[2], 0)
    equal(reloaded.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    equal(saved.totals.itemLootCount, 2)
end)

test("quality values decrease when tracked items are sold", function()
    local w = Mock.New():Load():Start()
    local id, link = 2103, "|Hitem:2103:0|h[Rare]|h"
    w.items[id] = { name = "Rare", link = link, quality = 3, sellPrice = 50 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    w.itemCounts[id] = 2; w:Fire("BAG_UPDATE_DELAYED"); w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 1; w.money = 1050
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(w.ns:GetSnapshot().sessionItemQualities[3], 50)
    equal(w.ns:GetSnapshot().sessionItemQualityCounts[3], 1)
    equal(w.ns.UI.windows.gold.q3Label:GetText(), "|cff0070ddRare|r (1)")
    equal(w.ns:GetSnapshot().sessionItemValue, 50)
end)

test("quality can resolve after a sold item's holdings are gone", function()
    local w = Mock.New():Load():Start()
    local id, link = 2104, "|Hitem:2104:0|h[Later quality]|h"
    w.secret = 99
    w.items[id] = { name = "Later quality", link = link, quality = 99, sellPrice = 50 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w.ns:GetSnapshot().sessionItemQualities.unknown, 50)
    equal(w.itemRequests[1], id)
    w.itemCounts[id] = 1; w:Fire("BAG_UPDATE_DELAYED"); w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 0; w.money = 1050
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(w.ns:GetSnapshot().sessionItemValue, 0)
    w.secret = nil; w.items[id].quality = 2
    w:Fire("ITEM_DATA_LOAD_RESULT", id, true)
    equal(w.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 0)
end)

test("quality data already cached on reload resolves before display", function()
    local w = Mock.New():Load():Start()
    local id, link = 2105, "|Hitem:2105:0|h[Cached]|h"
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    local reloaded = Mock.New(w:Data()):Load()
    reloaded.items[id] = { name = "Cached", link = link, quality = 4, sellPrice = 25 }
    reloaded:Start(true)
    equal(reloaded.ns:GetSnapshot().sessionItemQualities[4], 25)
    equal(reloaded.ns:GetSnapshot().sessionItemQualities.unknown, 0)
    equal(reloaded.ns.UI.windows.gold.q4Value:GetText(), reloaded.ns.Utils.Currency(25))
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
    equal(w:Data().session.itemValueCopper, 100)
    w.money = 1050; w:Fire("PLAYER_MONEY"); w:Tick(0)
    equal(w:Data().session.moneyCopper, 50)
    equal(w:Data().session.itemValueCopper, 50)
    equal(w:Data().totals.itemValueCopper, 50)
    equal(w.ns:GetSnapshot().sessionGoldTotal, 100)
    equal(w:Data().session.itemLootCount, 2)
    w:Fire("MERCHANT_CLOSED"); w:Tick(0)
end)

test("vendor sales consume older item holdings before the current farm session", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1006, "|Hitem:1006:0|h[Same ore]|h"
    w.items[itemID] = { name = "Same ore", link = link, sellPrice = 40 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    w.ns:ResetGoldSession()
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w:Data().session.itemValueCopper, 40)
    equal(w:Data().totals.itemValueCopper, 80)
    w.itemCounts[itemID] = 2; w:Fire("BAG_UPDATE_DELAYED")
    w:Fire("MERCHANT_SHOW")
    w.itemCounts[itemID] = 1; w.money = 1040
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(w:Data().session.itemValueCopper, 40)
    equal(w:Data().totals.itemValueCopper, 40)
    w:Fire("MERCHANT_CLOSED"); w:Tick(0)
end)

test("gold session reset clears session items but preserves lifetime item value", function()
    local w = Mock.New():Load():Start()
    local itemID, link = 1004, "|Hitem:1004:0|h[Session ore]|h"
    w.items[itemID] = { name = "Session ore", link = link, sellPrice = 99 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    w.ns:ResetGoldSession()
    equal(w:Data().session.itemLootCount, 0)
    equal(w:Data().session.itemValueCopper, 0)
    equal(w:Data().totals.itemLootCount, 1)
    equal(w:Data().totals.itemValueCopper, 99)
end)

test("turning gold tracking back on does not backfill disabled gains", function()
    local w = Mock.New():Load():Start()
    w.ns:SetSetting("enableGoldTracking", false)
    w.money = 2000
    w.ns:SetSetting("enableGoldTracking", true)
    w.money = 2100; w:Fire("PLAYER_MONEY")
    equal(w:Data().session.moneyCopper, 100)
end)

test("invalid gold samples do not invent expenses or subsequent income", function()
    local w = Mock.New():Load():Start()
    w.money = nil; w:Fire("PLAYER_MONEY")
    w.money = 1500; w:Fire("PLAYER_MONEY")
    equal(w:Data().session.moneySpentCopper, 0)
    equal(w:Data().session.moneyCopper, 0)
    w.money = 1600; w:Fire("PLAYER_MONEY")
    equal(w:Data().session.moneyCopper, 100)
end)

test("secret numbers are rejected before use", function()
    local w = Mock.New():Load():Start()
    w.secret = 1234567
    w.money, w.xp, w.level = w.secret, w.secret, w.secret
    equal(w.ns.API.GetMoney(), nil)
    equal(w.ns.API.GetUnitXP(), nil)
    equal(w.ns.API.GetUnitLevel(), nil)
    w:Fire("PLAYER_MONEY"); w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w:Data().totals.moneySpentCopper, 0)
    equal(w:Data().totals.xp, 0)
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
    equal(w:Data().session.xp, 0)
    w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w:Data().session.xp, 50)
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
        equal(w:Data().session.xp, 150)
        equal(w:Data().session.xpThisLevel, 50)
    end)
end

test("XP reset preceding the level API update retains the old baseline", function()
    local w = Mock.New():Load():Start()
    w.xp = 50; w:Fire("PLAYER_XP_UPDATE", "player")
    w.level, w.xpMax = 11, 1200
    w:Fire("PLAYER_LEVEL_UP", 11); w:Tick(1)
    equal(w:Data().session.xp, 150)
end)

test("disabled XP tracking does not backfill", function()
    local w = Mock.New():Load():Start()
    w.ns:SetSetting("enableXPTracking", false)
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    w.ns:SetSetting("enableXPTracking", true)
    w.xp = 975; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w:Data().session.xp, 25)
end)

test("skipped levels are explicitly marked incomplete", function()
    local w = Mock.New():Load():Start()
    w.level, w.xp, w.xpMax = 13, 50, 1600
    w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w:Data().session.xpIncomplete, true)
    equal(w:Data().session.xp, 150) -- known lower bound, no invented intermediate thresholds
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
    Mock.New(saved):Load():Start(true)
    equal(saved.schemaVersion, 10)
    equal(saved.session.moneyCopper, 500); equal(saved.totals.moneyCopper, 6000)
    equal(saved.session.itemLootCount, 0); equal(saved.totals.itemValueCopper, 0)
    equal(type(saved.session.itemHoldings), "table")
end)

test("schema v4 migration preserves historical loot as unknown", function()
    local saved = populated(); saved.schemaVersion = 4
    saved.session.itemLootCount, saved.totals.itemLootCount = 7, 40
    local w = Mock.New(saved):Load():Start(true)
    equal(saved.schemaVersion, 10)
    equal(saved.session.itemQualityCounts.unknown, 7)
    equal(saved.session.itemQualityCounts[2], 0)
    equal(saved.totals.itemLootCount, 40)
    equal(w.ns.UI.windows.gold.qualityLabels, nil)
end)

test("schema v5 migration preserves counts and resolves saved holding values", function()
    local saved = populated(); saved.schemaVersion = 5
    saved.session.itemHoldings = { [2300] = { count = 2, unitPrice = 20, priceKnown = true } }
    saved.totals.itemHoldings = { [2300] = { count = 2, unitPrice = 20, priceKnown = true } }
    saved.session.itemQualityCounts = { [2] = 2 }
    local w = Mock.New(saved):Load()
    w.items[2300] = { name = "Old", link = "|Hitem:2300:0|h[Old]|h", quality = 2, sellPrice = 20 }
    w:Start(true)
    equal(saved.session.itemQualityCounts[2], 2)
    equal(w.ns:GetSnapshot().sessionItemQualities[2], 40)
end)

test("reload preserves session, settings, positions and retired kills", function()
    local w = Mock.New(populated()):Load():Start(true)
    local data = w:Data()
    equal(data.session.startedAt, 9000); equal(data.session.goldStartedAt, 9500)
    equal(data.session.xp, 800); equal(data.session.moneyCopper, 500)
    equal(data.settings.enableGoldTracking, false); equal(data.settings.showXPFrame, false)
    equal(data.framePositions.gold.offsetX, 12); equal(data.totals.kills, 42)
    equal(data.session.kills, 7)
end)

test("relog starts a new session without touching lifetime or settings", function()
    local w = Mock.New(populated()):Load():Start(false)
    local data = w:Data()
    equal(data.session.startedAt, w.now); equal(data.session.goldStartedAt, w.now)
    equal(data.session.xp, 0); equal(data.session.moneyCopper, 0)
    equal(data.totals.moneyCopper, 6000); equal(data.totals.xp, 9000)
    equal(data.settings.xpFrameWidth, 540)
end)

test("zone transitions never reset or rebase a running session", function()
    local w = Mock.New():Load():Start()
    w.money = 1250; w:Fire("PLAYER_MONEY")
    local start = w:Data().session.startedAt
    w:Tick(10); w:Fire("PLAYER_ENTERING_WORLD", false, false)
    equal(w:Data().session.startedAt, start)
    equal(w:Data().session.moneyCopper, 250)
end)

test("missing lifecycle flags fail closed rather than guessing reload", function()
    local w = Mock.New(populated()):Load()
    w:Fire("ADDON_LOADED", "XPGoldTracker")
    w:Fire("PLAYER_ENTERING_WORLD")
    equal(w.ns.started, nil)
    equal(w:Data().session.moneyCopper, 500)
end)

test("farm reset settles pending money and only clears gold session", function()
    local w = Mock.New():Load():Start()
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    w:Tick(20)
    local xpStart = w:Data().session.startedAt
    w.money = 1300 -- no event yet: reset must settle the old farm interval
    w.ns:ResetGoldSession()
    equal(w:Data().totals.moneyCopper, 300)
    equal(w:Data().session.moneyCopper, 0)
    equal(w:Data().session.moneySpentCopper, 0)
    equal(w:Data().session.goldStartedAt, w.now)
    equal(w:Data().session.xp, 50)
    equal(w:Data().session.startedAt, xpStart)
    w:Fire("PLAYER_MONEY")
    equal(w:Data().session.moneyCopper, 0)
end)

test("future schemas are untouched and never start tracking", function()
    local saved = populated(); saved.schemaVersion = 99
    local w = Mock.New(saved):Load():Start()
    equal(w:Data(), saved); equal(saved.schemaVersion, 99)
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
    equal(saved.schemaVersion, 10); equal(saved.totals.xp, 125)
    equal(saved.settings.enableGoldTracking, true)
    equal(saved.settings.xpFontSize, 20); equal(saved.settings.xpFrameWidth, 300)
    equal(w:Data().session.moneyCopper, 0)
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
    equal(w:Data().session.moneyCopper, 200)
end)

test("fallback polling starts and stops with its module", function()
    local w = Mock.New(nil, { failEvent = "PLAYER_MONEY" }):Load():Start()
    w.ns:SetSetting("enableGoldTracking", false)
    w.money = 1200; w:Tick(2)
    equal(w:Data().session.moneyCopper, 0)
    w.ns:SetSetting("enableGoldTracking", true)
    w.money = 1250; w:Tick(1)
    equal(w:Data().session.moneyCopper, 50)
end)

test("played time is unavailable until a valid answer and then advances", function()
    local w = Mock.New():Load():Start()
    equal(w.requests, 1)
    equal(w.ns.PlayedTime.Get(), nil)
    w:Fire("TIME_PLAYED_MSG", 50000, 3000); w:Tick(5)
    local total, level = w.ns.PlayedTime.Get()
    equal(total, 50005); equal(level, 3005)
end)

test("v8 migration preserves old counters and attributes old holdings to unknown", function()
    local saved = {
        schemaVersion = 8,
        totals = { xp = 100, kills = 3, moneyCopper = 70, moneySpentCopper = 20,
            itemLootCount = 2, itemHoldings = { [42] = { count = 2, unitPrice = 10 } } },
        session = { xp = 40, kills = 1, moneyCopper = 30, moneySpentCopper = 5,
            itemLootCount = 1, itemHoldings = { [42] = { count = 1, unitPrice = 10 } } },
    }
    Mock.New(saved):Load():Start(true)
    equal(saved.schemaVersion, 10)
    equal(saved.totals.xp, 100); equal(saved.totals.zones.unknown.xp, 100)
    equal(saved.session.zones.unknown.moneyCopper, 30)
    equal(saved.totals.zones.unknown.kills, 3)
    equal(saved.totals.zones.unknown.itemValueCopper, 20)
    equal(saved.session.zones.unknown.itemValueCopper, 10)
    equal(saved.totals.zones.unknown.itemHoldings[42], 2)
    local reload = Mock.New(saved):Load():Start(true)
    equal(reload:Data().totals.zones.unknown.xp, 100)
    equal(saved.totals.zones.unknown.itemValueCopper, 20)
end)

test("character identity uses player GUID and retries an unavailable or secret GUID", function()
    local w = Mock.New():Load()
    w.guid, w.playerName, w.playerLastName = nil, "Tester", "Banker"
    w:Start()
    equal(w.ns.Database.IsReady(), false)
    equal(w.env.XPGoldTrackerDB, nil)
    w.guid, w.secret = "Player-1-00000001", "Player-1-00000001"
    w:Tick(5)
    equal(w.ns.Database.IsReady(), false)
    w.secret = nil
    w:Tick(5)
    equal(w:Data().character.guid, "Player-1-00000001")
    equal(w:Data().guid, "Player-1-00000001")
    equal(w:Data().name, "Tester Banker")
    equal(w:Data().character.class, "WARRIOR")
    equal(w:Data().character.faction, "Alliance")
    equal(w:Data().character.race, "Human")
    equal(w.ns.started, true)
    w.playerLastName = nil
    w:Fire("PLAYER_ENTERING_WORLD", false, false)
    equal(w:Data().character.lastName, nil)
    equal(w:Data().character.name, "Tester")
end)

test("a conflicting character GUID is never silently reassigned", function()
    local saved = { schemaVersion = 8, character = { guid = "Player-1-00000001" }, totals = { xp = 99 } }
    local w = Mock.New(nil, { legacy = saved }):Load()
    w.guid = "Player-1-00000002"
    w:Start(true)
    equal(saved.character.guid, "Player-1-00000001")
    equal(saved.totals.xp, 99)
    equal(w.env.XPGoldTrackerDB, nil)
    equal(w.ns.Database.IsReady(), false)
    assert(#w.messages > 0)
end)

test("account database keeps same-name characters separate by GUID", function()
    local first = Mock.New():Load():Start()
    first.money = 1100; first:Fire("PLAYER_MONEY")
    local account = first.env.XPGoldTrackerDB
    local second = Mock.New(nil, { account = account }):Load()
    second.guid = "Player-1-00000002"
    second:Start()
    second.money = 1250; second:Fire("PLAYER_MONEY")
    equal(account.chars["Player-1-00000001"].totals.moneyCopper, 100)
    equal(account.chars["Player-1-00000002"].totals.moneyCopper, 250)
    equal(account.chars["Player-1-00000001"].name, "Tester")
    equal(account.chars["Player-1-00000002"].guid, "Player-1-00000002")
end)

test("existing account character wins over old per-character data", function()
    local account = { schemaVersion = 1, chars = {
        ["Player-1-00000001"] = { schemaVersion = 10, totals = { xp = 200 } },
    } }
    local legacy = { schemaVersion = 10, totals = { xp = 100 } }
    local w = Mock.New(nil, { account = account, legacy = legacy }):Load():Start(true)
    equal(w:Data().totals.xp, 200)
    equal(legacy.totals.xp, 100)
end)

test("unsupported account schema is left untouched", function()
    local account = { schemaVersion = 2, chars = {} }
    local legacy = { schemaVersion = 10, totals = { xp = 100 } }
    local w = Mock.New(nil, { account = account, legacy = legacy }):Load():Start()
    equal(w.ns.Database.IsReady(), false)
    equal(account.schemaVersion, 2)
    equal(next(account.chars), nil)
    equal(legacy.totals.xp, 100)
    assert(#w.messages > 0)
end)

test("identity mismatch before entering the world cannot replace the bound GUID", function()
    local w = Mock.New():Load()
    w:Fire("ADDON_LOADED", "XPGoldTracker")
    local data = w:Data()
    w.guid = "Player-1-00000002"
    w:Fire("PLAYER_ENTERING_WORLD", true, false)
    equal(data.guid, nil)
    equal(data.character.guid, nil)
    equal(data.character.identityConflict, true)
    equal(w.ns.started, false)
    assert(#w.messages > 0)
end)

test("zone counters and wall time follow events while gold sessions reset separately", function()
    local w = Mock.New(nil, { zone = 11, zoneName = "Forest" }):Load():Start()
    w.xp, w.money = 950, 1100
    w:Fire("PLAYER_XP_UPDATE", "player")
    w:Fire("PLAYER_MONEY")
    w:Fire("CHAT_MSG_COMBAT_XP_GAIN", "Wolf dies, you gain 50 experience.")
    w:Tick(10)
    w.zone, w.zoneName = 22, "Town"
    w:Fire("ZONE_CHANGED_NEW_AREA")
    w.money = 1050; w:Fire("PLAYER_MONEY")
    w:Tick(5)
    w.ns:ResetGoldSession()
    local totals, session = w:Data().totals, w:Data().session
    equal(totals.zones[11].xp, 50)
    equal(totals.zones[11].name, "Forest")
    equal(totals.zones[11].nameLocale, "enUS")
    equal(totals.zones[11].kills, 1)
    equal(totals.zones[11].moneyCopper, 100)
    equal(totals.zones[22].moneySpentCopper, 50)
    equal(totals.zones[11].seconds, 10)
    equal(totals.zones[22].seconds, 5)
    equal(session.zones[11].xp, 50)
    equal(session.zones[11].moneyCopper, 0)
    equal(session.zones[22].moneySpentCopper, 0)
    equal(session.zones[22].goldSeconds, 0)
    w:Tick(3); w:Fire("PLAYER_LOGOUT")
    equal(session.zones[22].seconds, 8)
    equal(session.zones[22].goldSeconds, 3)
    equal(session.endedAt, w.now)
    equal(w:Data().capturedAt, w.now)
    local reload = Mock.New(w:Data(), { zone = 22 }):Load()
    reload.now = w.now + 5
    reload:Start(true)
    equal(reload:Data().session.endedAt, nil)
    equal(reload:Data().session.zones[22].seconds, 8)
end)

test("zone wall time continues while paused but gold session time does not", function()
    local w = Mock.New(nil, { zone = 11 }):Load():Start()
    w:Tick(5)
    w.ns:SetGoldSessionRunning(false)
    w:Tick(7)
    w.ns:SetGoldSessionRunning(true)
    w:Tick(3)
    w:Fire("PLAYER_LOGOUT")
    local zone = w:Data().session.zones[11]
    equal(zone.seconds, 15)
    equal(zone.goldSeconds, 8)
end)

test("zone item values follow loot origin through revaluation, sale and farm reset", function()
    local w = Mock.New(nil, { zone = 11 }):Load():Start()
    local db = w.ns.Database
    db.AddItemLoot(42, 2, 10, 1, 5)
    w.zone = 22; w:Fire("ZONE_CHANGED_NEW_AREA")
    db.AddItemLoot(42, 3, 20, 1, 5)
    local totals, session = w:Data().totals, w:Data().session
    equal(totals.itemValueCopper, 100)
    equal(totals.zones[11].itemValueCopper, 40)
    equal(totals.zones[22].itemValueCopper, 60)
    equal(db.ConsumeSoldItems(42, 3), 3)
    equal(totals.itemValueCopper, 40)
    equal(totals.zones[11].itemValueCopper, 0)
    equal(totals.zones[22].itemValueCopper, 40)
    equal(session.zones[22].itemValueCopper, 40)
    w.ns:ResetGoldSession()
    equal(session.itemValueCopper, 0)
    equal(session.zones[22].itemValueCopper, 0)
    equal(totals.zones[22].itemValueCopper, 40)
end)

test("vendor sales consume old zone holdings before a newer farm session", function()
    local w = Mock.New(nil, { zone = 11 }):Load():Start()
    local db = w.ns.Database
    db.AddItemLoot(42, 2, 10, 1, 5)
    w.ns:ResetGoldSession()
    w.zone = 22; w:Fire("ZONE_CHANGED_NEW_AREA")
    db.AddItemLoot(42, 3, 10, 1, 5)
    db.ConsumeSoldItems(42, 3)
    local totals, session = w:Data().totals, w:Data().session
    equal(totals.zones[11].itemValueCopper, 0)
    equal(totals.zones[22].itemValueCopper, 20)
    equal(session.zones[22].itemValueCopper, 20)
    equal(totals.itemValueCopper, 20)
end)

test("zone item values respect the maximum total without exceeding it", function()
    local w = Mock.New(nil, { zone = 11 }):Load():Start()
    local db = w.ns.Database
    db.AddItemLoot(42, 4503599627370495, 1, 1, 1)
    w.zone = 22; w:Fire("ZONE_CHANGED_NEW_AREA")
    db.AddItemLoot(43, 4503599627370497, 1, 1, 1)
    local totals = w:Data().totals
    equal(totals.itemValueCopper, 9007199254740991)
    equal(totals.zones[11].itemValueCopper + totals.zones[22].itemValueCopper,
        totals.itemValueCopper)
end)

test("zone and item-origin limits explicitly fall back to unknown", function()
    local w = Mock.New(nil, { zone = 11 }):Load():Start()
    w.ns.Constants.MaxTrackedZones = 1
    w.ns.Constants.MaxZoneItemEntries = 1
    w.ns.Database.AddItemLoot(42, 1, 10, 1, 5)
    w.ns.Database.AddItemLoot(43, 1, 20, 1, 5)
    local totals = w:Data().totals
    equal(totals.zones[11].itemValueCopper, 10)
    equal(totals.zones.unknown.itemValueCopper, 20)
    w.zone = 22; w:Fire("ZONE_CHANGED_NEW_AREA")
    w.money = 1100; w:Fire("PLAYER_MONEY")
    equal(totals.zones.unknown.moneyCopper, 100)
    equal(totals.zones[22], nil)
    assert(#w.messages >= 2)
end)

test("missing and secret zone samples are recorded as unknown", function()
    local w = Mock.New():Load():Start()
    w.money = 1100; w:Fire("PLAYER_MONEY")
    w.zone, w.secret = 42, 42
    w:Fire("ZONE_CHANGED_NEW_AREA")
    w.money = 1150; w:Fire("PLAYER_MONEY")
    equal(w:Data().totals.zones.unknown.moneyCopper, 150)
    equal(w:Data().totals.zones[42], nil)
end)

test("played replies persist their original sample and never invent a level clock", function()
    local w = Mock.New():Load():Start()
    equal(w:Data().played, nil)
    w:Fire("TIME_PLAYED_MSG", 50000, 3000)
    w:Tick(10)
    local played = w:Data().played
    equal(played.totalSeconds, 50000); equal(played.levelSeconds, 3000)
    equal(played.level, 10); equal(played.receivedAt, 10000)
    w.ns.PlayedTime.Request()
    w:Fire("PLAYER_LEVEL_UP", 11)
    w:Fire("TIME_PLAYED_MSG", 50020, 3010)
    played = w:Data().played
    equal(played.totalSeconds, 50020)
    equal(played.levelSeconds, nil); equal(played.level, nil)
    equal(played.receivedAt, 10010)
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

test("missing locale keys do not recurse and translations fall back to English", function()
    for _, locale in ipairs({ "enUS", "deDE", "frFR" }) do
        local w = Mock.New(nil, { locale = locale }):Load()
        equal(w.ns.L.MISSING_TRANSLATION, "MISSING_TRANSLATION")
        if locale == "deDE" then
            w.ns.Locales.deDE.HELP = nil
            equal(w.ns.L.HELP, w.ns.Locales.enUS.HELP)
        end
    end
end)

test("sync commands show localized messages instead of missing keys", function()
    for _, locale in ipairs({ "enUS", "deDE" }) do
        local w = Mock.New(nil, { locale = locale }):Load():Start()
        w.ns.Commands.Sync("connection")
        equal(w.env.XPGoldTrackerDB.syncConnectionId, "connection")
        assert(w.messages[#w.messages]:find(w.ns.L.SYNC_ENABLED, 1, true))
        w.ns.Commands.Sync("off")
        equal(w.env.XPGoldTrackerDB.syncConnectionId, nil)
        assert(w.messages[#w.messages]:find(w.ns.L.SYNC_DISABLED, 1, true))
    end
end)

test("gold baseline is committed before callbacks can reenter tracking", function()
    local w = Mock.New():Load():Start()
    w.ns:RegisterCallback("TRACKING_CHANGED", function() w.ns.Tracking.TrackMoney() end)
    w.money = 1250; w:Fire("PLAYER_MONEY")
    equal(w:Data().session.moneyCopper, 250)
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
    equal(#w.categories[1].panel.controls, 7)
    for index = 2, 3 do
        local page = w.categories[index].panel
        page:Show()
        equal(#page.controls, index == 2 and 8 or 10)
    end
end)

test("combat blocks opening options and defers registration", function()
    local w = Mock.New():Load()
    w.combat = true; w:Start()
    equal(#w.categories, 0)
    w.ns.UI:OpenOptions()
    equal(w.openedCategory, nil)
    w.ns.Commands.Route("config")
    equal(w.ns.UI.optionsWindow, nil)
    w.combat = false; w:Fire("PLAYER_REGEN_ENABLED")
    equal(#w.categories, 3)
    equal(w.openedCategory, nil) -- never unexpectedly open the UI when combat ends
    w.ns.UI:OpenOptions(); equal(w.openedCategory, 1)
end)

test("standalone settings reuse pages and close without the game menu", function()
    local w = Mock.New(nil, { installedAddons = { TradeSkillMaster = true } }):Load():Start()
    equal(w.ns.UI.optionsWindow, nil)
    w.ns.Commands.Route("config")
    local window = w.ns.UI.optionsWindow
    equal(window:IsShown(), true)
    equal(w.env.SettingsPanel:IsShown(), false)
    equal(w.openedCategory, nil)
    equal(#window.pages[1].controls, 7)
    equal(window.pages[2].controls, nil)
    window.tabs[2].scripts.OnClick()
    equal(window.pages[1]:IsShown(), false)
    equal(window.pages[2]:IsShown(), true)
    equal(#window.pages[2].controls, 8)
    window.pages[2].controls[3]:SetValue(480)
    equal(w.ns.Database.GetSetting("xpFrameWidth"), 480)
    window.tabs[3].scripts.OnClick()
    equal(window.pages[2]:IsShown(), false)
    equal(#window.pages[3].controls, 10)
    local tsm = window.pages[3].controls[4]
    tsm:SetChecked(false); tsm.scripts.OnClick(tsm)
    equal(w.ns.Database.GetSetting("useTSM"), false)
    tsm:SetChecked(true); tsm.scripts.OnClick(tsm)
    equal(w.ns.Database.GetSetting("useTSM"), true)
    w:PressEscape()
    equal(window:IsShown(), false)
    equal(w.gameMenuShown, nil)
    w.ns.Commands.Route("config")
    equal(window.pages[3]:IsShown(), true)
    window.closeButton.scripts.OnClick()
    equal(window:IsShown(), false)
    equal(w.gameMenuShown, nil)
    w.ns.UI:OpenOptions()
    equal(w.openedCategory, 1)
    equal(w.env.SettingsPanel:IsShown(), true)
end)

test("gold settings share display and price options with the context menu", function()
    local options = { installedAddons = { Auctionator = true, TradeSkillMaster = true } }
    local w = Mock.New(nil, options):Load():Start()
    local id, link = 3903, "|Hitem:3903:0|h[Ore]|h"
    w.items[id] = { name = "Ore", link = link, quality = 2, sellPrice = 50 }
    w.env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 300 end } } }
    w.env.TSM_API = {
        ToItemString = function() return "i:3903" end,
        GetCustomPriceValue = function(source)
            return ({ DBRegionMarketAvg = 200, DBMarket = 250 })[source]
        end,
    }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(w.ns:GetSnapshot().sessionItemValue, 200)
    w.ns.Commands.Route("config")
    local window = w.ns.UI.optionsWindow
    window.tabs[3].scripts.OnClick()
    local page, gold = window.pages[3], w.ns.UI.windows.gold
    equal(page.displayMenu:GetText(), w.ns.L.DISPLAY_INFO)
    equal(page.priceMenu:GetText(), w.ns.L.PRICE_SOURCES)
    page.displayMenu:GenerateMenu()
    local q2
    for _, entry in ipairs(page.displayMenu.menu.checkboxes) do
        if entry.value == "goldRow_q2" then q2 = entry end
    end
    assert(q2)
    q2.onSelect(q2.value)
    equal(gold.q2Label:IsShown(), false)
    gold.scripts.OnMouseUp(gold, "RightButton")
    local contextDisplay = w.contextMenu.buttons[4]
    for _, entry in ipairs(contextDisplay.checkboxes) do
        if entry.value == "goldRow_q2" then
            equal(entry.isSelected(entry.value), false)
            entry.onSelect(entry.value)
        end
    end
    equal(q2.isSelected(q2.value), true)
    equal(gold.q2Label:IsShown(), true)
    page.priceMenu:GenerateMenu()
    local group = page.priceMenu.menu.buttons[3]
    local market, region = group.checkboxes[3], group.checkboxes[6]
    market.onSelect(market.value); region.onSelect(region.value)
    equal(w.ns:GetSnapshot().sessionItemValue, 250)
    gold.scripts.OnMouseUp(gold, "RightButton")
    local contextGroup = w.contextMenu.buttons[5].buttons[3]
    equal(contextGroup.checkboxes[3].isSelected(contextGroup.checkboxes[3].value), true)
    equal(contextGroup.checkboxes[6].isSelected(contextGroup.checkboxes[6].value), false)
    w.ns:SetSetting("useTSM", false)
    page.priceMenu:GenerateMenu()
    equal(page.priceMenu.menu.buttons[3].checkboxes[3].enabled, false)
    equal(w.ns:GetSnapshot().sessionItemValue, 300)
    local blizzardPage = w.categories[3].panel
    blizzardPage:Show()
    blizzardPage.priceMenu:GenerateMenu()
    equal(blizzardPage.priceMenu.menu.buttons[3].checkboxes[3].enabled, false)
    equal(blizzardPage.priceMenu.menu.buttons[3].checkboxes[3].isSelected(market.value), true)
    local reload = Mock.New(w:Data(), options):Load():Start(true)
    reload.categories[3].panel:Show()
    reload.categories[3].panel.priceMenu:GenerateMenu()
    equal(reload.categories[3].panel.priceMenu.menu.buttons[3].checkboxes[3].isSelected(market.value), true)
end)

test("gold settings menus work when the gold frame has never been shown", function()
    local w = Mock.New({ settings = { showGoldFrame = false } }):Load():Start(true)
    equal(w.ns.UI.windows.gold, nil)
    local page = w.categories[3].panel
    page:Show()
    page.displayMenu:GenerateMenu()
    page.priceMenu:GenerateMenu()
    equal(#page.displayMenu.menu.checkboxes, 16)
    equal(#page.priceMenu.menu.buttons, 6)
    equal(w.ns.UI.windows.gold, nil)
end)

test("settings tooltips explain controls and labels in both locales", function()
    for _, locale in ipairs({ "enUS", "deDE" }) do
        local w = Mock.New(nil, { locale = locale }):Load():Start()
        local pages = { w.categories[1].panel, w.categories[2].panel, w.categories[3].panel }
        local keys = {
            { "TRACK_XP", "TRACK_GOLD", "DEBUG", "HIDE_MINIMAP" },
            { "TRACK_XP", "SHOW_XP", "WIDTH", "HEIGHT", "FONT_SIZE", "TRANSPARENCY", "FONT" },
            { "TRACK_GOLD", "SHOW_GOLD", "USE_AUCTIONATOR", "USE_TSM",
                "WIDTH", "HEIGHT", "FONT_SIZE", "TRANSPARENCY", "FONT" },
        }
        local function check(control, key)
            local tooltip = w.env.GameTooltip
            tooltip:Hide()
            control.scripts.OnEnter(control)
            equal(tooltip.owner, control)
            equal(tooltip:GetText(), w.ns.L[key])
            equal(tooltip.lines[1], w.ns.L[key .. "_TOOLTIP"])
            assert(tooltip.lines[1] ~= key .. "_TOOLTIP")
            equal(tooltip:IsShown(), true)
            control.scripts.OnLeave(control)
            equal(tooltip:IsShown(), false)
        end
        for index, page in ipairs(pages) do
            page:Show()
            for controlIndex, key in ipairs(keys[index]) do
                local control = page.controls[controlIndex]
                check(control, key)
                check(control.tooltipLabel, key)
            end
        end
        local reset
        for _, frame in ipairs(w.frames) do
            if frame.parent == pages[1] and frame.text == w.ns.L.RESET_GOLD then reset = frame end
        end
        assert(reset)
        check(reset, "RESET_GOLD")
        check(pages[3].displayMenu, "DISPLAY_INFO")
        check(pages[3].priceMenu, "PRICE_SOURCES")
        w.ns.Commands.Route("config")
        w.ns.UI.optionsWindow.tabs[3].scripts.OnClick()
        check(w.ns.UI.optionsWindow.pages[3].controls[3].tooltipLabel, "USE_AUCTIONATOR")
    end
end)

test("font selections apply independently and persist across reload", function()
    local w = Mock.New():Load():Start()
    local xp, gold = w.ns.UI.windows.xp, w.ns.UI.windows.gold
    local xpPage, goldPage = w.categories[2].panel, w.categories[3].panel
    xpPage:Show(); goldPage:Show()
    local dropdown = xpPage.fontDropdown
    equal(dropdown:GetText(), w.ns.L.FONT_DEFAULT)
    dropdown:GenerateMenu()
    equal(#dropdown.menu.entries, 4)
    local arial = dropdown.menu.entries[2]
    equal(arial.isSelected(arial.value), false)
    arial.selectValue(arial.value)
    equal(dropdown:GetText(), w.ns.L.FONT_ARIAL)
    for _, label in ipairs(xp.labels) do equal(label:GetFont(), "Fonts\\ARIALN.TTF") end
    for _, label in ipairs(gold.labels) do equal(label:GetFont(), "font.ttf") end
    w.ns:SetSetting("goldFont", "skurri")
    for _, label in ipairs(gold.labels) do equal(label:GetFont(), "Fonts\\skurri.ttf") end
    w:Tick(5)
    equal(xp.levelText:GetFont(), "Fonts\\ARIALN.TTF")
    goldPage.fontDropdown:GenerateMenu()
    local morpheus = goldPage.fontDropdown.menu.entries[3]
    morpheus.selectValue(morpheus.value)
    for _, label in ipairs(gold.labels) do equal(label:GetFont(), "Fonts\\MORPHEUS.TTF") end
    equal(xp.levelText:GetFont(), "Fonts\\ARIALN.TTF")
    w.ns.Commands.Route("config")
    w.ns.UI.optionsWindow.tabs[2].scripts.OnClick()
    equal(w.ns.UI.optionsWindow.pages[2].fontDropdown:GetText(), w.ns.L.FONT_ARIAL)
    local reload = Mock.New(w:Data()):Load():Start(true)
    equal(reload.ns.UI.windows.xp.levelText:GetFont(), "Fonts\\ARIALN.TTF")
    equal(reload.ns.UI.windows.gold.characterLabel:GetFont(), "Fonts\\MORPHEUS.TTF")
    reload.ns:SetSetting("xpFont", "default")
    for _, label in ipairs(reload.ns.UI.windows.xp.labels) do equal(label:GetFont(), "font.ttf") end
    equal(reload.ns.UI.windows.gold.characterLabel:GetFont(), "Fonts\\MORPHEUS.TTF")
    reload.ns:SetSetting("goldFont", "invalid")
    equal(reload.ns.Database.GetSetting("goldFont"), "default")
    equal(reload.ns.UI.windows.gold.characterLabel:GetFont(), "font.ttf")
end)

test("font choice works for lazy frames and reports missing fonts", function()
    local path = "Fonts\\skurri.ttf"
    local w = Mock.New({ settings = { showXPFrame = false } }, { failFont = path }):Load():Start(true)
    equal(w.ns.UI.windows.xp, nil)
    local page = w.categories[2].panel
    page:Show()
    w.ns:SetSetting("xpFont", "arial")
    w.ns:SetSetting("showXPFrame", true)
    equal(w.ns.UI.windows.xp.levelText:GetFont(), "Fonts\\ARIALN.TTF")
    w.ns:SetSetting("showXPFrame", false)
    page.fontDropdown:GenerateMenu()
    page.fontDropdown.menu.entries[4].selectValue("skurri")
    w.ns:SetSetting("showXPFrame", true)
    equal(w.ns.UI.windows.xp.levelText:GetFont(), "font.ttf")
    local found = 0
    for _, message in ipairs(w.messages) do
        if message:find(path, 1, true) then found = found + 1 end
    end
    equal(found, 1)
    w.ns:SetSetting("enableXPTracking", false)
    equal(page.fontDropdown.enabled, false)
    equal(page.fontDropdown.alpha, 0.4)
    w.ns:SetSetting("enableXPTracking", true)
    equal(page.fontDropdown.enabled, true)
end)

test("sliders clamp values and do not write when merely synchronized", function()
    local w = Mock.New():Load():Start()
    local page = w.categories[2].panel
    local count = 0
    w.ns:RegisterCallback("SETTINGS_CHANGED", function() count = count + 1 end)
    page:Show(); equal(count, 0)
    local width = page.controls[3]
    width:SetValue(480)
    equal(w:Data().settings.xpFrameWidth, 480)
    equal(count, 1)
    width.sync(); equal(count, 1)
end)

test("module settings disable and re-enable their sliders", function()
    local w = Mock.New():Load():Start()
    local page = w.categories[2].panel
    page:Show()
    equal(page.controls[3].enabled, true)
    w.ns:SetSetting("enableXPTracking", false)
    equal(page.controls[1]:GetChecked(), false)
    equal(page.controls[3].enabled, false)
    equal(page.controls[3].alpha, 0.4)
    w.ns:SetSetting("enableXPTracking", true)
    equal(page.controls[3].enabled, true)
end)

test("checkboxes synchronize after slash-command changes", function()
    local w = Mock.New():Load():Start()
    w.categories[2].panel:Show()
    local showXP = w.categories[2].panel.controls[2]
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
    equal(w:Data().settings.minimapAngle, 0)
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
    equal(w.ns.UI.optionsWindow:IsShown(), true)
    equal(w.env.SettingsPanel:IsShown(), false)
    button.scripts.OnClick(button, "RightButton")
    equal(w.ns.UI.optionsWindow:IsShown(), false)
    equal(w.gameMenuShown, nil)
end)

test("goldframe context menu resets the farm session and opens settings", function()
    local w = Mock.New():Load():Start()
    local gold = w.ns.UI.windows.gold
    local itemID, link = 1005, "|Hitem:1005:0|h[Menu ore]|h"
    w.items[itemID] = { name = "Menu ore", link = link, sellPrice = 80 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(gold.totalItemValueLabel, nil)
    equal(gold.totalTotalValue:GetText(), w.ns.Utils.Currency(0))
    gold.scripts.OnMouseUp(gold, "RightButton")
    equal(#w.contextMenu.buttons, 6)
    equal(w.contextMenu.entries[1].text, w.ns.L.GOLDFARM_MENU)
    equal(w.contextMenu.buttons[1].text, w.ns.L.SESSION_START)
    equal(w.contextMenu.buttons[2].text, w.ns.L.SESSION_STOP)
    equal(w.contextMenu.buttons[3].text, w.ns.L.SESSION_CLEAR)
    equal(w.contextMenu.buttons[4].text, w.ns.L.DISPLAY_INFO)
    equal(w.contextMenu.buttons[5].text, w.ns.L.PRICE_SOURCES)
    equal(w.contextMenu.buttons[6].text, w.ns.L.OPEN_SETTINGS)
    equal(w.contextMenu.buttons[1].enabled, false)
    equal(w.contextMenu.buttons[2].enabled, true)
    w.contextMenu.buttons[3].callback()
    equal(w:Data().session.itemValueCopper, 0)
    equal(w:Data().totals.itemValueCopper, 80)
    equal(gold.resetButton, nil)
    gold.scripts.OnMouseUp(gold, "RightButton")
    w.contextMenu.buttons[6].callback()
    equal(w.ns.UI.optionsWindow:IsShown(), true)
    equal(w.env.SettingsPanel:IsShown(), false)
end)

test("session menu pauses only farm gains and time across reload and module toggles", function()
    local w = Mock.New():Load():Start()
    local gold = w.ns.UI.windows.gold
    w:Tick(5)
    w.money = 1100
    gold.scripts.OnMouseUp(gold, "RightButton")
    w.contextMenu.buttons[2].callback()
    equal(w.ns:GetSnapshot().sessionGold, 100)
    equal(w.ns:GetSnapshot().totalGold, 100)
    gold.scripts.OnMouseUp(gold, "RightButton")
    equal(w.contextMenu.buttons[1].enabled, true)
    equal(w.contextMenu.buttons[2].enabled, false)
    local id, link = 3001, "|Hitem:3001:0|h[Paused loot]|h"
    w.items[id] = { name = "Paused loot", link = link, quality = 2, sellPrice = 25 }
    w.money = 1300; w:Fire("PLAYER_MONEY")
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    w:Tick(10)
    equal(w.ns:GetSnapshot().goldElapsed, 5)
    equal(w.ns:GetSnapshot().sessionGold, 100)
    equal(w.ns:GetSnapshot().totalGold, 300)
    equal(w.ns:GetSnapshot().sessionItemsLooted, 0)
    equal(w.ns:GetSnapshot().totalItemsLooted, 2)
    equal(w.ns:GetSnapshot().sessionItemValue, 0)

    local reload = Mock.New(w:Data()):Load()
    reload.now, reload.money = w.now + 20, w.money
    reload.items[id] = w.items[id]
    reload:Start(true)
    equal(reload.ns:GetSnapshot().goldElapsed, 5)
    equal(reload.ns.Database.IsGoldSessionRunning(), false)
    reload.ns:SetSetting("enableGoldTracking", false)
    reload.ns.UI.windows.gold.scripts.OnMouseUp(reload.ns.UI.windows.gold, "RightButton")
    equal(reload.contextMenu.buttons[1].enabled, false)
    reload:Tick(5)
    reload.ns:SetSetting("enableGoldTracking", true)
    reload:Tick(5)
    equal(reload.ns:GetSnapshot().goldElapsed, 5)
    gold = reload.ns.UI.windows.gold
    reload.money = 1250
    gold.scripts.OnMouseUp(gold, "RightButton")
    reload.contextMenu.buttons[1].callback()
    equal(reload.ns:GetSnapshot().sessionSpent, 0)
    equal(reload.ns:GetSnapshot().totalSpent, 50)
    reload:Tick(5)
    reload.money = 1300; reload:Fire("PLAYER_MONEY")
    equal(reload.ns:GetSnapshot().goldElapsed, 10)
    equal(reload.ns:GetSnapshot().sessionGold, 150)
    equal(reload.ns:GetSnapshot().totalGold, 350)
    gold.scripts.OnMouseUp(gold, "RightButton")
    reload.contextMenu.buttons[2].callback()
    reload.contextMenu.buttons[3].callback()
    reload:Tick(5)
    equal(reload.ns:GetSnapshot().goldElapsed, 0)
    equal(reload.ns.Database.IsGoldSessionRunning(), false)
    equal(reload.ns:GetSnapshot().sessionGold, 0)
    equal(reload.ns:GetSnapshot().totalGold, 350)
    local relog = Mock.New(reload:Data()):Load():Start()
    equal(relog.ns.Database.IsGoldSessionRunning(), true)
end)

test("vendor sales while paused adjust session holdings but only lifetime cash", function()
    local w = Mock.New():Load():Start()
    local id, link = 3002, "|Hitem:3002:0|h[Sale loot]|h"
    w.items[id] = { name = "Sale loot", link = link, quality = 2, sellPrice = 50 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    w.itemCounts[id] = 2; w:Fire("BAG_UPDATE_DELAYED")
    w.ns:SetGoldSessionRunning(false)
    w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 1; w.money = 1050
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(w.ns:GetSnapshot().sessionGold, 0)
    equal(w.ns:GetSnapshot().totalGold, 50)
    equal(w.ns:GetSnapshot().sessionItemValue, 50)
    equal(w.ns:GetSnapshot().sessionItemQualityCounts[2], 1)
end)

test("items header collapses remaining counts and value without changing row choices", function()
    local w = Mock.New():Load():Start()
    local gold = w.ns.UI.windows.gold
    gold.lootToggle.scripts.OnClick(gold.lootToggle, "LeftButton")
    equal(gold.lootHeaderLabel:GetText(), "[+] " .. w.ns.L.LOOT_QUALITY_HEADER .. " (0)")
    equal(gold.lootHeaderValue:GetText(), w.ns.Utils.Currency(0))
    gold.lootToggle.scripts.OnClick(gold.lootToggle, "LeftButton")
    gold.lootToggle.scripts.OnDragStart()
    gold.lootToggle.scripts.OnDragStop()
    assert(w.ns.Database.GetFramePosition("gold"))
    local id, link = 3900, "|Hitem:3900:0|h[Ore]|h"
    local rareID, rareLink = 3901, "|Hitem:3901:0|h[Other]|h"
    local unknown = "|Hitem:3902:0|h[Unknown]|h"
    w.items[id] = { name = "Ore", link = link, quality = 2, sellPrice = 50 }
    w.items[rareID] = { name = "Other", link = rareLink, quality = 6, sellPrice = 25 }
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, link, 2))
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF_MULTIPLE, rareLink, 3))
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, unknown))
    equal(select(3, gold.sessionHeaderLabel:GetPoint()), -30)
    equal(select(3, gold.farmDurationLabel:GetPoint()), -50)
    equal(gold.lootHeaderLabel:GetText(), "[-] " .. w.ns.L.LOOT_QUALITY_HEADER)
    equal(gold.lootHeaderValue:IsShown(), false)
    local initialHeight = gold:GetHeight()
    gold.lootToggle.scripts.OnClick(gold.lootToggle, "LeftButton")
    equal(gold.lootHeaderLabel:GetText(), "[+] " .. w.ns.L.LOOT_QUALITY_HEADER .. " (6)")
    equal(gold.lootHeaderValue:GetText(), w.ns.Utils.Currency(175))
    equal(gold.lootHeaderValue:IsShown(), true)
    equal(gold.dividers.lootHeader:IsShown(), false)
    equal(gold:GetHeight(), initialHeight - 6 * (w.ns.Database.GetSetting("goldFontSize") + 8))
    for quality = 0, 5 do
        equal(gold["q" .. quality .. "Label"]:IsShown(), false)
        equal(w.ns.Database.GetSetting("goldRow_q" .. quality), true)
    end
    w:Fire("CHAT_MSG_LOOT", string.format(w.env.LOOT_ITEM_SELF, link))
    equal(gold.lootHeaderLabel:GetText(), "[+] " .. w.ns.L.LOOT_QUALITY_HEADER .. " (7)")
    equal(gold.lootHeaderValue:GetText(), w.ns.Utils.Currency(225))
    w.itemCounts[id] = 3; w:Fire("BAG_UPDATE_DELAYED"); w:Fire("MERCHANT_SHOW")
    w.itemCounts[id] = 2; w.money = 1050
    w:Fire("PLAYER_MONEY"); w:Fire("BAG_UPDATE_DELAYED"); w:Tick(0)
    equal(gold.lootHeaderLabel:GetText(), "[+] " .. w.ns.L.LOOT_QUALITY_HEADER .. " (6)")
    equal(gold.lootHeaderValue:GetText(), w.ns.Utils.Currency(175))
    gold.lootToggle.scripts.OnClick(gold.lootToggle, "RightButton")
    equal(w.contextMenu.buttons[4].text, w.ns.L.DISPLAY_INFO)
    w.ns:SetSetting("goldRow_q1", false)
    local reload = Mock.New(w:Data()):Load():Start(true)
    gold = reload.ns.UI.windows.gold
    equal(gold.lootHeaderLabel:GetText(), "[+] " .. reload.ns.L.LOOT_QUALITY_HEADER .. " (6)")
    equal(gold.lootHeaderValue:GetText(), reload.ns.Utils.Currency(175))
    gold.lootToggle.scripts.OnClick(gold.lootToggle, "LeftButton")
    equal(gold.lootHeaderLabel:GetText(), "[-] " .. reload.ns.L.LOOT_QUALITY_HEADER)
    equal(gold.lootHeaderValue:IsShown(), false)
    equal(gold.q1Label:IsShown(), false)
    equal(gold.q2Label:IsShown(), true)
    equal(gold.dividers.lootHeader:IsShown(), true)
end)

test("goldframe context menu controls and persists individual rows", function()
    local w = Mock.New(nil, { locale = "deDE" }):Load():Start()
    local gold = w.ns.UI.windows.gold
    gold.scripts.OnMouseUp(gold, "RightButton")
    local menu, choices = w.contextMenu.buttons[4], {}
    equal(#menu.checkboxes, 16)
    for index, name in ipairs(w.ns.Constants.GoldDisplayRows) do
        local entry = menu.checkboxes[index]
        equal(entry.value, "goldRow_" .. name)
        equal(entry.isSelected(entry.value), true)
        choices[name] = entry
    end
    local titles = {}
    for _, entry in ipairs(menu.entries) do
        if entry.kind == "title" then titles[#titles + 1] = entry.text end
    end
    equal(#titles, 3)
    equal(titles[1], w.ns.L.GOLD_SESSION_HEADER)
    equal(titles[2], w.ns.L.LOOT_QUALITY_HEADER)
    equal(titles[3], w.ns.L.GOLD_LIFETIME_HEADER)
    equal(choices.q2.text .. " (0)", gold.q2Label:GetText())
    local initialHeight = gold:GetHeight()
    for quality = 0, 5 do
        local entry = choices["q" .. quality]
        entry.onSelect(entry.value)
        equal(entry.isSelected(entry.value), false)
        equal(gold["q" .. quality .. "Label"]:IsShown(), false)
        equal(gold["q" .. quality .. "Value"]:IsShown(), false)
    end
    equal(gold.lootHeaderLabel:IsShown(), false)
    equal(gold.dividers.lootHeader:IsShown(), false)
    equal(gold:GetHeight(), initialHeight - 7 * (w.ns.Database.GetSetting("goldFontSize") + 8))
    choices.character.onSelect(choices.character.value)
    equal(gold.characterValue:IsShown(), false)
    equal(select(3, gold.farmDurationLabel:GetPoint()), -10 - (w.ns.Database.GetSetting("goldFontSize") + 8))
    w.money = 1100; w:Fire("PLAYER_MONEY")
    equal(w:Data().session.moneyCopper, 100)
    local reload = Mock.New(w:Data(), { locale = "deDE" }):Load():Start(true)
    local restored = reload.ns.UI.windows.gold
    equal(restored.characterLabel:IsShown(), false)
    equal(restored.lootHeaderLabel:IsShown(), false)
    equal(restored.q2Value:IsShown(), false)
    restored.scripts.OnMouseUp(restored, "RightButton")
    for _, entry in ipairs(reload.contextMenu.buttons[4].checkboxes) do
        if entry.value == "goldRow_q2" then
            equal(entry.isSelected(entry.value), false)
            entry.onSelect(entry.value)
        end
    end
    equal(restored.q2Label:IsShown(), true)
    equal(restored.lootHeaderLabel:IsShown(), true)
    equal(restored.dividers.lootHeader:IsShown(), true)
    equal(restored.q1Label:IsShown(), false)
    for _, entry in ipairs(reload.contextMenu.buttons[4].checkboxes) do
        if entry.isSelected(entry.value) then entry.onSelect(entry.value) end
    end
    equal(restored:IsShown(), true)
    equal(restored:GetHeight(), reload.ns.Database.GetSetting("goldFrameHeight"))
    restored.scripts.OnMouseUp(restored, "RightButton")
    equal(#reload.contextMenu.buttons[4].checkboxes, 16)
end)

test("all legacy slash aliases share the central router", function()
    local w = Mock.New():Load():Start()
    local slash = w.env.SlashCmdList
    slash.XPGOLDTRACKERXP(); equal(w.ns.UI.windows.xp:IsShown(), false)
    slash.XPGOLDTRACKERGOLD(""); equal(w.ns.UI.windows.gold:IsShown(), false)
    slash.XPGOLDTRACKEROPTIONS(); equal(w.ns.UI.optionsWindow:IsShown(), true)
    w.money = 1300; slash.XPGOLDTRACKERGOLD("reset")
    equal(w:Data().session.moneyCopper, 0)
    equal(w:Data().totals.moneyCopper, 300)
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
    local w = Mock.New(nil, { legacy = saved }):Load()
    w:Fire("ADDON_LOADED", "XPGoldGained")
    equal(w.ns.Database.IsReady(), false)
    w:Start(true)
    assert(w:Data() ~= saved)
    equal(w:Data().totals.moneyCopper, 6000)
    equal(w:Data().session.xp, 800)
    equal(w:Data().settings.showXPFrame, false)
    equal(w:Data().framePositions.gold.offsetX, 12)
    equal(saved.schemaVersion, 2)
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
    w:Tick(1)
    equal(w:Data().session.xp, 0)
    equal(w.ns.UI.windows.xp.bar:GetValue(), 0.95)
end)

test("unavailable XP clears stale progress without recording a false delta", function()
    local w = Mock.New():Load():Start()
    w.xp = nil; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.ns.UI.windows.xp.bar:GetValue(), 0)
    equal(w:Data().session.xp, 0)
    w.xp = 950; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w.ns.UI.windows.xp.bar:GetValue(), 0.95)
    equal(w:Data().session.xp, 0)
end)

test("an unavailable player level is never interpreted as a level-zero baseline", function()
    local w = Mock.New():Load()
    w.level = 0
    w:Start()
    equal(w.ns.API.GetUnitLevel(), nil)
    w.level = 10; w:Fire("PLAYER_XP_UPDATE", "player")
    equal(w:Data().session.xp, 0)
    equal(w:Data().session.xpIncomplete, false)
end)

test("feedback form builds prefilled GitHub issue links from the templates", function()
    local w = Mock.New(nil, { installedAddons = { TradeSkillMaster = true } }):Load():Start()
    w.env.SlashCmdList.XPGOLDTRACKER("bug")
    local dialog = w.ns.UI.feedbackDialog
    equal(dialog:IsShown(), true)
    equal(dialog.kind, "bug")
    equal(dialog.privacy:GetText(), w.ns.L.FEEDBACK_PRIVACY)
    dialog.generateButton.scripts.OnClick()
    equal(dialog.urlBox:GetText(), "")
    assert(dialog.status:GetText():find(w.ns.L.FEEDBACK_TITLE, 1, true))
    local inputs = dialog.forms.bug.inputs
    dialog.titleBox:SetText("Gold wrong")
    inputs.problem:SetText("A & B")
    inputs.reproduction:SetText("1. x\n2. y")
    inputs.expected:SetText("ok")
    dialog.generateButton.scripts.OnClick()
    local url = dialog.urlBox:GetText()
    local prefix = "https://github.com/rerlache/wow-addon-XPGoldTracker/issues/new?template=bug_report.yml"
        .. "&title=%5BBug%5D%3A+Gold+wrong&addon-version=9.9.9&client-version=Forever+1.60.1+%28build+12345%29"
    equal(url:sub(1, #prefix), prefix)
    assert(url:find("&problem=A+%26+B", 1, true))
    assert(url:find("&reproduction=1.+x%0A2.+y", 1, true))
    assert(url:find("&extra-context=Diagnostics", 1, true))
    assert(url:find("WARRIOR", 1, true) and url:find("TradeSkillMaster", 1, true))
    assert(not url:find("Tester", 1, true), "character name must never be reported")
    equal(w.focused, dialog.urlBox)
    dialog.urlBox.scripts.OnTextChanged(dialog.urlBox, true)
    equal(dialog.urlBox:GetText(), url)
    dialog.diagnostics:SetChecked(false)
    dialog.generateButton.scripts.OnClick()
    assert(dialog.urlBox:GetText():find("&addon-version=9.9.9&client-version=", 1, true))
    equal(dialog.urlBox:GetText():find("extra-context", 1, true), nil)

    dialog.tabs.feature.scripts.OnClick()
    equal(dialog.kind, "feature")
    equal(dialog.urlBox:GetText(), "")
    dialog.forms.feature.inputs.problem:SetText("p")
    dialog.forms.feature.inputs.proposal:SetText("q")
    dialog.diagnostics:SetChecked(true)
    dialog.generateButton.scripts.OnClick()
    url = dialog.urlBox:GetText()
    assert(url:find("?template=feature_request.yml&title=%5BFeature%5D%3A+Gold+wrong", 1, true))
    assert(url:find("&context=Diagnostics", 1, true) and not url:find("addon-version", 1, true))

    local copied = 0
    for _, message in ipairs(w.messages) do
        if message:find(w.ns.L.FEEDBACK_COPIED, 1, true) then copied = copied + 1 end
    end
    equal(copied, 0)
    dialog.urlBox.scripts.OnKeyDown(dialog.urlBox, "C")
    w:Tick(1)
    equal(dialog:IsShown(), true) -- plain "C" is not a copy shortcut
    w.env.IsControlKeyDown = function() return true end
    dialog.urlBox.scripts.OnKeyDown(dialog.urlBox, "C")
    dialog.urlBox.scripts.OnKeyDown(dialog.urlBox, "C")
    equal(dialog:IsShown(), true) -- closing waits for the native copy
    w:Tick(1)
    equal(dialog:IsShown(), false)
    for _, message in ipairs(w.messages) do
        if message:find(w.ns.L.FEEDBACK_COPIED, 1, true) then copied = copied + 1 end
    end
    equal(copied, 1)
end)

test("feedback privacy notice is localized", function()
    local w = Mock.New(nil, { locale = "deDE" }):Load():Start()
    w.ns.Commands.Route("bug")
    equal(w.ns.UI.feedbackDialog.privacy:GetText(), w.ns.L.FEEDBACK_PRIVACY)
    assert(w.ns.L.FEEDBACK_PRIVACY:find("öffentlich", 1, true))
end)

test("bug feedback includes the packaged pre-release version even without diagnostics", function()
    local w = Mock.New():Load():Start()
    w.addonVersion = "1.1.0-alpha.2"
    local url = w.ns.Feedback.BuildURL("bug", "Title", { problem = "example" }, false)
    assert(url:find("&addon-version=1.1.0-alpha.2&client-version=", 1, true))
    equal(url:find("Diagnostics", 1, true), nil)
end)

test("feedback is available before tracking is ready", function()
    local w = Mock.New():Load()
    w.ns.Commands.Route("feature")
    equal(w.ns.UI.feedbackDialog:IsShown(), true)
    equal(w.ns.UI.feedbackDialog.kind, "feature")
end)

test("too-long feedback offers a copyable link to a new issue instead of truncating", function()
    local w = Mock.New():Load():Start()
    local limit = w.ns.Constants.Feedback.MaxURLLength
    local short, shortTooLong = w.ns.Feedback.BuildURL("bug", "Title", { problem = "x" }, false)
    equal(shortTooLong, false)
    assert(short:find("&problem=x", 1, true))
    assert(short:find("+%E2%80%94+Interface", 1, true), "non-ASCII bytes are fully percent-encoded")
    w.ns.Commands.Route("bug")
    local dialog = w.ns.UI.feedbackDialog
    local inputs = dialog.forms.bug.inputs
    dialog.titleBox:SetText("Long")
    inputs.problem:SetText(string.rep("ä", 1000))
    inputs.reproduction:SetText("r")
    inputs.expected:SetText("e")
    dialog.generateButton.scripts.OnClick()
    equal(dialog.urlBox:GetText(), "")
    equal(dialog.notice:IsShown(), true)
    assert(dialog.notice.message:GetText():find(tostring(limit), 1, true))
    local url = dialog.notice.urlBox:GetText()
    assert(#url <= limit)
    assert(url:find("?template=bug_report.yml&title=%5BBug%5D%3A+Long&addon-version=9.9.9", 1, true))
    assert(url:find("&extra-context=Diagnostics", 1, true))
    equal(url:find("&problem=", 1, true), nil)
    equal(w.focused, dialog.notice.urlBox)
    w:PressEscape()
    equal(dialog.notice:IsShown(), false) -- Escape returns to the form first
    equal(dialog:IsShown(), true)
    dialog.generateButton.scripts.OnClick()
    w.env.IsControlKeyDown = function() return true end
    dialog.notice.urlBox.scripts.OnKeyDown(dialog.notice.urlBox, "C")
    w:Tick(1)
    equal(dialog:IsShown(), false)
    local copied = false
    for _, message in ipairs(w.messages) do
        if message:find(w.ns.L.FEEDBACK_COPIED_EMPTY, 1, true) then copied = true end
    end
    equal(copied, true)
    w.ns.Commands.Route("bug")
    equal(dialog.notice:IsShown(), false)
end)
test("frames let clicks pass through according to lock state, mode, and modifier key", function()
    local w = Mock.New():Load():Start()
    local xp, gold = w.ns.UI.windows.xp, w.ns.UI.windows.gold
    local L = w.ns.L
    equal(xp.point[1], "TOP"); equal(xp.point[3], "TOP"); equal(xp.point[4], 0)
    equal(gold.point[1], "LEFT"); equal(gold.point[3], "LEFT"); equal(gold.point[5], 0)
    local function modifierRegistered()
        for _, frame in ipairs(w.frames) do
            if frame.events.MODIFIER_STATE_CHANGED then return true end
        end
        return false
    end
    local function lockEntry(menu)
        for _, entry in ipairs(menu.checkboxes) do
            if entry.text == L.LOCK_FRAME then return entry end
        end
    end
    equal(w.ns.Database.GetSetting("clickThroughMode"), "both")
    equal(w.ns.Database.GetSetting("interactionModifier"), "ALT")
    equal(xp.mouseEnabled, true)
    equal(gold.mouseEnabled, true)
    equal(gold.lootToggle.mouseEnabled, true)
    equal(modifierRegistered(), true)

    xp.scripts.OnMouseUp(xp, "RightButton")
    local xpLock = lockEntry(w.contextMenu)
    equal(xpLock.isSelected(xpLock.value), false)
    xpLock.onSelect(xpLock.value)
    equal(w.ns.Database.GetSetting("xpFrameLocked"), true)
    equal(xp.mouseEnabled, false)
    equal(gold.mouseEnabled, true)

    w.modifiers.ALT = true; w:Fire("MODIFIER_STATE_CHANGED", "LALT", 1)
    equal(xp.mouseEnabled, true) -- the menu can unlock it again
    xp.scripts.OnDragStart(xp)
    equal(xp.isMoving, true) -- the modifier also moves locked frames
    w.modifiers.ALT = false; w:Fire("MODIFIER_STATE_CHANGED", "LALT", 0)
    equal(xp.mouseEnabled, false)
    equal(xp.isMoving, false) -- releasing the modifier finishes and saves the drag
    assert(w:Data().framePositions.xp)

    gold.scripts.OnMouseUp(gold, "RightButton")
    equal(lockEntry(w.contextMenu).isSelected(lockEntry(w.contextMenu).value), false)
    gold.scripts.OnDragStart(gold)
    equal(gold.isMoving, true)
    w.ns:SetSetting("clickThroughMode", "modifier")
    equal(gold.mouseEnabled, false)
    equal(gold.lootToggle.mouseEnabled, false)
    equal(gold.isMoving, false) -- an interrupted drag is finished and saved
    assert(w:Data().framePositions.gold)
    w.ns:SetSetting("interactionModifier", "SHIFT")
    w.modifiers.SHIFT = true; w:Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    equal(gold.mouseEnabled, true)
    equal(xp.mouseEnabled, true)

    w.ns:SetSetting("clickThroughMode", "lock")
    equal(modifierRegistered(), false)
    equal(xp.mouseEnabled, false)
    equal(gold.mouseEnabled, true)

    w.ns.Commands.Route("config")
    local window = w.ns.UI.optionsWindow
    local general = window.pages[1]
    equal(general.clickThroughDropdown:GetText(), L.CLICK_THROUGH_LOCK)
    equal(general.modifierDropdown.enabled, false)
    equal(general.interactionHint:GetText(), L.INTERACTION_HINT_LOCK)
    w.ns:SetSetting("clickThroughMode", "both")
    equal(modifierRegistered(), true)
    equal(general.modifierDropdown.enabled, true)
    assert(general.interactionHint:GetText():find(L.MODIFIER_SHIFT, 1, true))
    window.tabs[2].scripts.OnClick()
    local lock = window.pages[2].lockCheckbox
    equal(lock:GetChecked(), true)
    lock:SetChecked(false); lock.scripts.OnClick(lock)
    equal(w.ns.Database.GetSetting("xpFrameLocked"), false)
    equal(xp.mouseEnabled, true)
end)

io.write(string.format("\n%d passed, %d failed (%s)\n", passed, failed, _VERSION))
if failed > 0 then error("Regression tests failed") end
