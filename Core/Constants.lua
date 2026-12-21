local addonName, ns = ...

ns.Constants = {
    SchemaVersion = 10,
    MaxTrackedItemTypes = 500,
    MaxTrackedZones = 500,
    MaxZoneItemEntries = 5000,
    Icon = ("Interface\\AddOns\\%s\\Media\\XPGoldTracker"):format(addonName),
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
        clickThroughMode = { default = "both", values = { "lock", "modifier", "both" } },
        interactionModifier = { default = "ALT", values = { "ALT", "CTRL", "SHIFT" } },
        xpFrameLocked = { default = false },
        goldFrameLocked = { default = false },
    },
    Feedback = {
        IssueURL = "https://github.com/rerlache/wow-addon-XPGoldTracker/issues/new",
        MaxURLLength = 4000,
        MaxTitleLetters = 120,
        MaxFieldLetters = 1000,
        -- Field ids mirror .github/ISSUE_TEMPLATE/*.yml so GitHub pre-fills the issue form.
        Report = {
            header = "Diagnostics (generated in game):",
            addon = "- Addon version: %s",
            client = "- Client: %s",
            locale = "- Locale: %s",
            character = "- Character: level %s %s",
            pricing = "- Pricing addons: %s",
            clientFormat = "Forever %s (build %s) — Interface %s",
            unknown = "unknown",
            none = "none",
        },
        Templates = {
            bug = {
                file = "bug_report.yml",
                titlePrefix = "[Bug]: ",
                versionField = "addon-version",
                clientField = "client-version",
                diagnosticsField = "extra-context",
                fields = {
                    { id = "problem", label = "FEEDBACK_BUG_PROBLEM", required = true },
                    { id = "reproduction", label = "FEEDBACK_BUG_REPRODUCTION", required = true },
                    { id = "expected", label = "FEEDBACK_BUG_EXPECTED", required = true },
                    { id = "errors", label = "FEEDBACK_BUG_ERRORS" },
                    { id = "extra-context", label = "FEEDBACK_BUG_CONTEXT" },
                },
            },
            feature = {
                file = "feature_request.yml",
                titlePrefix = "[Feature]: ",
                diagnosticsField = "context",
                fields = {
                    { id = "problem", label = "FEEDBACK_FEATURE_PROBLEM", required = true },
                    { id = "proposal", label = "FEEDBACK_FEATURE_PROPOSAL", required = true },
                    { id = "alternatives", label = "FEEDBACK_FEATURE_ALTERNATIVES" },
                    { id = "context", label = "FEEDBACK_FEATURE_CONTEXT" },
                },
            },
        },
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
