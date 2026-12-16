local addonName, ns = ...

ns.Constants = {
    SchemaVersion = 6,
    MaxTrackedItemTypes = 500,
    Icon = "Interface\\Icons\\INV_Misc_Coin_01",
    MinimapRadius = 104,
    TSMPriceSources = {
        "DBRegionMarketAvg", "DBRegionSaleAvg", "DBRegionHistorical",
        "DBMarket", "DBMinBuyout", "DBRecent", "DBHistorical",
    },
    GoldDisplayRows = {
        "character", "farmDuration",
        "sessionCash", "sessionSpent", "sessionItemValue", "sessionTotal", "sessionRate",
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
for _, name in ipairs(ns.Constants.GoldDisplayRows) do
    ns.Constants.Settings["goldRow_" .. name] = { default = true }
end
