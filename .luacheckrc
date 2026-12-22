std = "lua51"
max_line_length = false
unused_args = false
ignore = { "211/addonName" } -- WoW passes the same named namespace pair to every file.

globals = {
    "XPGoldDB", "XPGoldTrackerDB", "SlashCmdList", "SLASH_XPGOLDTRACKER1", "SLASH_XPGOLDTRACKER2",
    "SLASH_XPGOLDTRACKEROPTIONS1", "SLASH_XPGOLDTRACKEROPTIONS2",
    "SLASH_XPGOLDTRACKERXP1", "SLASH_XPGOLDTRACKERXP2",
    "SLASH_XPGOLDTRACKERGOLD1", "SLASH_XPGOLDTRACKERGOLD2",
    "SLASH_XPGOLDSYNC1",
    "StaticPopupDialogs",
}
read_globals = {
    "CreateFrame", "UIParent", "Minimap", "GameTooltip", "DEFAULT_CHAT_FRAME",
    "C_Timer", "C_Item", "C_AddOns", "C_Container", "C_Map", "ItemLocation", "NUM_BAG_SLOTS", "Auctionator", "TSM_API",
    "Settings", "MenuUtil", "RegisterGameMenuEscHandler", "GameMenuEscPriority",
    "GetLocale", "GetMoney", "GetXPExhaustion", "UnitXP", "UnitXPMax", "UnitLevel",
    "UnitName", "UnitFullName", "UnitGUID", "UnitFactionGroup", "UnitRace", "GetRealmName", "GetRealZoneText",
    "GetMaxPlayerLevel", "RequestTimePlayed", "InCombatLockdown",
    "GetCursorPosition", "issecretvalue", "geterrorhandler", "time",
    "COMBATLOG_XPGAIN_FIRSTPERSON", "COMBATLOG_XPGAIN_FIRSTPERSON_GROUP", "COMBATLOG_XPGAIN_FIRSTPERSON_RAID",
    "COMBATLOG_XPGAIN_EXHAUSTION1", "COMBATLOG_XPGAIN_EXHAUSTION1_GROUP", "COMBATLOG_XPGAIN_EXHAUSTION1_RAID",
    "COMBATLOG_XPGAIN_EXHAUSTION2", "COMBATLOG_XPGAIN_EXHAUSTION2_GROUP", "COMBATLOG_XPGAIN_EXHAUSTION2_RAID",
    "COMBATLOG_XPGAIN_EXHAUSTION4", "COMBATLOG_XPGAIN_EXHAUSTION4_GROUP", "COMBATLOG_XPGAIN_EXHAUSTION4_RAID",
    "COMBATLOG_XPGAIN_EXHAUSTION5", "COMBATLOG_XPGAIN_EXHAUSTION5_GROUP", "COMBATLOG_XPGAIN_EXHAUSTION5_RAID",
    "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF",
    "LOOT_ITEM_CREATED_SELF", "GetBuildInfo", "UnitClass", "ChatFontNormal", "IsControlKeyDown", "IsMetaKeyDown", "IsAltKeyDown", "IsShiftKeyDown",
    "ScrollingEdit_OnTextChanged", "ScrollingEdit_OnCursorChanged", "ScrollingEdit_OnUpdate",
    "StaticPopup_Show",
}

-- Standalone tests may use file APIs; addon runtime code must not.
files["Core/**/*.lua"] = { not_globals = { "io", "os", "package", "require", "loadfile", "dofile" } }
files["Modules/**/*.lua"] = { not_globals = { "io", "os", "package", "require", "loadfile", "dofile" } }
files["UI/**/*.lua"] = { not_globals = { "io", "os", "package", "require", "loadfile", "dofile" } }
files["Locales/**/*.lua"] = { not_globals = { "io", "os", "package", "require", "loadfile", "dofile" } }