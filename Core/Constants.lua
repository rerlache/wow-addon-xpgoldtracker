local addonName, ns = ...

ns.Constants = {
    SchemaVersion = 8,
    MaxTrackedItemTypes = 500,
    Icon = "Interface\\Icons\\INV_Misc_Coin_01",
    MinimapRadius = 104,
    FontChoices = {
        { id = "default", label = "FONT_DEFAULT" },
        { id = "arial", label = "FONT_ARIAL", path = "Fonts\\ARIALN.TTF" },
        { id = "morpheus", label = "FONT_MORPHEUS", path = "Fonts\\MORPHEUS.TTF" },
        { id = "skurri", label = "FONT_SKURRI", path = "Fonts\\skurri.ttf" },
    },
    TSMPriceSources = {
        "DBMarket", "DBMinBuyout", "Destroy", "DBRegionMarketAvg",
        "DBRegionSaleAvg", "DBRegionHistorical", "DBRecent", "DBHistorical",
    },
    GoldDisplayRows = {
        "character",
        "farmDuration", "sessionCash", "sessionSpent", "sessionItemValue", "sessionTotal", "sessionRate",
        "q0", "q1", "q2", "q3", "q4", "q5",
        "totalCash", "totalSpent", "totalTotal",
    },
    Settings = {
        enableGoldTracking = { default = true },
        enableXPTracking = { default = true },
        useAuctionator = { default = true },
        useTSM = { default = true },
        tsmPriceSource = { default = "DBRegionMarketAvg" },
        showXPFrame = { default = true },
        showGoldFrame = { default = true },
        enableDebugLogging = { default = false },
        hideMinimapButton = { default = false },
        minimapAngle = { default = math.rad(220), min = -math.pi * 2, max = math.pi * 2 },
        xpFrameWidth = { default = 600, min = 300, max = 600, step = 10 },
        xpFrameHeight = { default = 120, min = 80, max = 300, step = 10 },
        xpFontSize = { default = 12, min = 8, max = 20, step = 1 },
        xpFrameTransparency = { default = 100, min = 0, max = 100, step = 1 },
        goldFrameWidth = { default = 320, min = 300, max = 700, step = 10 },
        goldFrameHeight = { default = 260, min = 220, max = 400, step = 10 },
        goldFontSize = { default = 12, min = 8, max = 20, step = 1 },
        goldFrameTransparency = { default = 100, min = 0, max = 100, step = 1 },
        goldItemsExpanded = { default = true },
    },
    CounterKeys = { "kills", "moneyCopper", "moneySpentCopper", "xp", "xpThisLevel", "startingLevel", "itemLootCount" },
    AnchorPoints = {
        TOPLEFT = true,
        TOP = true,
        TOPRIGHT = true,
        LEFT = true,
        CENTER = true,
        RIGHT = true,
        BOTTOMLEFT = true,
        BOTTOM = true,
        BOTTOMRIGHT = true,
    },
}
ns.Constants.Settings.tsmPriceSource.values = ns.Constants.TSMPriceSources
local fontValues, fontPaths = {}, {}
for _, font in ipairs(ns.Constants.FontChoices) do
    fontValues[#fontValues + 1] = font.id
    fontPaths[font.id] = font.path
end
ns.Constants.FontPaths = fontPaths
ns.Constants.Settings.xpFont = { default = "default", values = fontValues }
ns.Constants.Settings.goldFont = { default = "default", values = fontValues }
for _, name in ipairs(ns.Constants.GoldDisplayRows) do
    ns.Constants.Settings["goldRow_" .. name] = { default = true }
end
for quality = 0, 7 do
    local prefix = "goldPrice_q" .. quality .. "_"
    ns.Constants.Settings[prefix .. "Auctionator"] = { default = true }
    for _, source in ipairs(ns.Constants.TSMPriceSources) do
        ns.Constants.Settings[prefix .. source] = { default = source == "DBRegionMarketAvg" }
    end
end
