local addonName, ns = ...

local function route(message)
    local command = string.lower(tostring(message or "")):match("^%s*(.-)%s*$")
    if command == "help" or command == "?" then
        ns:Message("HELP"); return
    end
    if command == "bug" or command == "feature" then
        ns.Feedback.Open(command); return
    end
    if not ns.Database.IsReady() then
        ns:Message("NOT_READY"); return
    end
    if command == "" or command == "config" then
        ns:FireCallback("OPEN_OPTIONS")
    elseif command == "toggle" then
        local show = not (ns.Database.GetSetting("showXPFrame") or ns.Database.GetSetting("showGoldFrame"))
        ns:SetSetting("showXPFrame", show)
        ns:SetSetting("showGoldFrame", show)
    elseif command == "xp" or command == "gold" then
        local key = command == "xp" and "showXPFrame" or "showGoldFrame"
        ns:SetSetting(key, not ns.Database.GetSetting(key))
    elseif command == "reset" or command == "gold reset" then
        ns:ResetGoldSession()
    elseif command == "debug" then
        ns:SetSetting("enableDebugLogging", not ns.Database.GetSetting("enableDebugLogging"))
        ns:Message("DEBUG_STATE", ns.Database.GetSetting("enableDebugLogging") and ns.L.ON or ns.L.OFF)
    else
        ns:Message("UNKNOWN_COMMAND")
    end
end

ns.Commands = { Route = route }
SLASH_XPGOLDTRACKER1 = "/xgt"
SLASH_XPGOLDTRACKER2 = "/xgg"
SLASH_XPGOLDTRACKEROPTIONS1 = "/xgto"
SLASH_XPGOLDTRACKEROPTIONS2 = "/xggo"
SLASH_XPGOLDTRACKERXP1 = "/xgtxp"
SLASH_XPGOLDTRACKERXP2 = "/xggxp"
SLASH_XPGOLDTRACKERGOLD1 = "/xgtgold"
SLASH_XPGOLDTRACKERGOLD2 = "/xgggold"
SlashCmdList.XPGOLDTRACKER = route
SlashCmdList.XPGOLDTRACKEROPTIONS = function() route("config") end
SlashCmdList.XPGOLDTRACKERXP = function() route("xp") end
SlashCmdList.XPGOLDTRACKERGOLD = function(message)
    local command = tostring(message or ""):match("^%s*(.-)%s*$")
    route(command == "" and "gold" or ("gold " .. command))
end
