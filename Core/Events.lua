local addonName, ns = ...
local Events = {}
ns.Events = Events
local frame = CreateFrame("Frame") -- Infrastructure only; no visual Core widgets.
local handlers, registered = {}, {}
local fallbackMoney, fallbackXP, worldEntered = false, false, false

local function onEvent(_, event, ...)
    local handler = handlers[event]
    if handler then handler(...) end
end
frame:SetScript("OnEvent", onEvent)

function Events.Register(event, handler)
    if registered[event] then
        handlers[event] = handler; return true
    end
    local ok = pcall(frame.RegisterEvent, frame, event)
    if not ok then
        ns:WarnOnce("EVENT_ERROR", event); return false
    end
    handlers[event], registered[event] = handler, true
    return true
end

function Events.Unregister(event)
    if registered[event] then frame:UnregisterEvent(event) end
    handlers[event], registered[event] = nil, nil
end

local function pollFallback()
    if fallbackMoney then ns.Tracking.TrackMoney() end
    if fallbackXP then ns.Tracking.TrackXP() end
end

local function enterWorld(initialLogin, reloadingUI)
    ns:Debug("PLAYER_ENTERING_WORLD", initialLogin, reloadingUI)
    if not worldEntered then
        if type(initialLogin) ~= "boolean" or type(reloadingUI) ~= "boolean" then
            ns:WarnOnce("LIFECYCLE_ERROR")
            return
        end
        if not initialLogin and not reloadingUI then
            ns:WarnOnce("LIFECYCLE_ERROR")
            return
        end
        if initialLogin and not reloadingUI then ns.Database.ResetSession() end
        ns.Tracking.ResetBaselines()
        worldEntered, ns.started = true, true
        ns.Tracking.RequestPendingItemData()
        ns.PlayedTime.Request()
        ns:FireCallback("WORLD_READY")
    end
    ns:FireCallback("SAFE_UI_READY")
end

local function xpUpdate(unit)
    if unit == "player" then ns.Tracking.TrackXP() end
end
local function restedXPChanged()
    if ns.started then ns:FireCallback("TRACKING_CHANGED") end
end
local function levelUp(newLevel)
    if not ns.started then return end
    ns.Tracking.MobLevelUp(newLevel)
    ns.Tracking.QueueXP()
    ns.PlayedTime.LevelUp()
end
local function safeUI() ns:FireCallback("SAFE_UI_READY") end
local function logout()
    ns.Tracking.TrackMoney()
    ns.Tracking.TrackXP()
end

local function addonLoaded(loadedName)
    if loadedName ~= addonName then return end
    Events.Unregister("ADDON_LOADED")
    if not ns.Database.Initialize() then return end
    Events.Register("PLAYER_ENTERING_WORLD", enterWorld)
    Events.Register("PLAYER_REGEN_ENABLED", safeUI)
    Events.Register("PLAYER_LOGOUT", logout)
    Events.Register("TIME_PLAYED_MSG", ns.PlayedTime.Receive)
    Events.Register("UPDATE_EXHAUSTION", restedXPChanged)
    Events.Register("PLAYER_UPDATE_RESTING", restedXPChanged)
    fallbackMoney = not Events.Register("PLAYER_MONEY", ns.Tracking.TrackMoney)
    fallbackXP = not Events.Register("PLAYER_XP_UPDATE", xpUpdate)
    if not Events.Register("PLAYER_LEVEL_UP", levelUp) then fallbackXP = true end
    ns.Tracking.ConfigureMobXP(Events.Register("CHAT_MSG_COMBAT_XP_GAIN", ns.Tracking.TrackMobXP))
    Events.Register("CHAT_MSG_LOOT", ns.Tracking.TrackLootMessage)
    Events.Register("ITEM_DATA_LOAD_RESULT", ns.Tracking.ItemDataLoaded)
    Events.Register("BAG_UPDATE_DELAYED", ns.Tracking.TrackItemCounts)
    Events.Register("MERCHANT_SHOW", ns.Tracking.MerchantOpened)
    Events.Register("MERCHANT_CLOSED", ns.Tracking.MerchantClosed)
    if fallbackMoney or fallbackXP then
        ns:WarnOnce("POLLING_LIMIT")
        C_Timer.NewTicker(1, pollFallback)
    end
    ns:FireCallback("DATABASE_READY")
end
Events.Register("ADDON_LOADED", addonLoaded)
