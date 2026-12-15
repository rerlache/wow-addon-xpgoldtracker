std = "lua51"
max_line_length = false
unused_args = false
ignore = { "211/addonName" } -- WoW passes the same named namespace pair to every file.

globals = {
    "XPGoldDB", "SlashCmdList", "SLASH_XPGOLDTRACKER1", "SLASH_XPGOLDTRACKER2",
    "SLASH_XPGOLDTRACKEROPTIONS1", "SLASH_XPGOLDTRACKEROPTIONS2",
    "SLASH_XPGOLDTRACKERXP1", "SLASH_XPGOLDTRACKERXP2",
    "SLASH_XPGOLDTRACKERGOLD1", "SLASH_XPGOLDTRACKERGOLD2",
}
read_globals = {
    "CreateFrame", "UIParent", "Minimap", "GameTooltip", "DEFAULT_CHAT_FRAME",
    "C_Timer", "Settings", "GetLocale", "GetMoney", "UnitXP", "UnitXPMax", "UnitLevel",
    "UnitName", "GetMaxPlayerLevel", "RequestTimePlayed", "InCombatLockdown",
    "GetCursorPosition", "issecretvalue", "geterrorhandler", "time",
}

-- Standalone tests may use file APIs; addon runtime code must not.
files["Core/**/*.lua"] = { not_globals = { "io", "os", "package", "require", "loadfile", "dofile" } }
files["UI/**/*.lua"] = { not_globals = { "io", "os", "package", "require", "loadfile", "dofile" } }
files["Locales/**/*.lua"] = { not_globals = { "io", "os", "package", "require", "loadfile", "dofile" } }