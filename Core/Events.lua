local addonName, ns = ...
local Events = {}
ns.Events = Events
local frame = CreateFrame("Frame") -- Infrastructure only; no visual Core widgets.
local handlers, registered = {}, {}
local fallbackMoney, fallbackXP, worldEntered = false, false, false
local fallbackTicker
local identityTicker
local initializationTicker
local pendingInitialLogin, pendingReload, pendingWorld
local initialize

local function updateCharacter()
    local character = ns.API.GetCharacter()
    if not ns.Database.UpdateCharacter(character) then
        ns.started = false
        if identityTicker then identityTicker:Cancel(); identityTicker = nil end
        return false
    end
    if character.guid and identityTicker then
        identityTicker:Cancel()
        identityTicker = nil
    elseif not character.guid and not identityTicker then
        identityTicker = C_Timer.NewTicker(5, updateCharacter)
    end
    return true
end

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
    if not ns.Database.IsReady() then
        if not pendingWorld then
            pendingInitialLogin, pendingReload, pendingWorld = initialLogin, reloadingUI, true
        end
        initialize()
        return
    end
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
        if not updateCharacter() then return end
        if initialLogin and not reloadingUI then ns.Database.ResetSession() end
        ns.Database.ResumeSession()
        ns.Tracking.ResetBaselines()
        worldEntered, ns.started = true, true
        ns.Zones.Refresh()
        ns.Tracking.RequestPendingItemData()
        ns.PlayedTime.Request()
        ns:FireCallback("WORLD_READY")
    else
        if not updateCharacter() then return end
        ns.Zones.Refresh()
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
local function zoneChanged()
    if ns.started then ns.Zones.Refresh() end
end
local function logout()
    if not ns.started then return end
    ns.Tracking.TrackMoney()
    ns.Tracking.TrackXP()
    ns.Zones.Stop()
    if identityTicker then identityTicker:Cancel(); identityTicker = nil end
    if ns.started then ns.Database.EndSession(time()) end
end

local function configureTrackingEvents()
    if not ns.Database.IsReady() then return end
    if ns.Database.GetSetting("enableXPTracking") then
        fallbackXP = not Events.Register("PLAYER_XP_UPDATE", xpUpdate)
        if not Events.Register("PLAYER_LEVEL_UP", levelUp) then fallbackXP = true end
        ns.Tracking.ConfigureMobXP(Events.Register("CHAT_MSG_COMBAT_XP_GAIN", ns.Tracking.TrackMobXP))
    else
        fallbackXP = false
        Events.Unregister("PLAYER_XP_UPDATE")
        Events.Unregister("PLAYER_LEVEL_UP")
        Events.Unregister("CHAT_MSG_COMBAT_XP_GAIN")
        ns.Tracking.ConfigureMobXP(false)
    end
    if ns.Database.GetSetting("enableGoldTracking") then
        fallbackMoney = not Events.Register("PLAYER_MONEY", ns.Tracking.TrackMoney)
        Events.Register("CHAT_MSG_LOOT", ns.Tracking.TrackLootMessage)
        Events.Register("BAG_UPDATE_DELAYED", ns.Tracking.TrackItemCounts)
        Events.Register("MERCHANT_SHOW", ns.Tracking.MerchantOpened)
        Events.Register("MERCHANT_CLOSED", ns.Tracking.MerchantClosed)
    else
        fallbackMoney = false
        Events.Unregister("PLAYER_MONEY")
        Events.Unregister("CHAT_MSG_LOOT")
        Events.Unregister("BAG_UPDATE_DELAYED")
        Events.Unregister("MERCHANT_SHOW")
        Events.Unregister("MERCHANT_CLOSED")
    end
    if fallbackMoney or fallbackXP then
        ns:WarnOnce("POLLING_LIMIT")
        if not fallbackTicker then fallbackTicker = C_Timer.NewTicker(1, pollFallback) end
    elseif fallbackTicker then
        fallbackTicker:Cancel()
        fallbackTicker = nil
    end
end

local function modifierChanged(key, down)
    ns:FireCallback("MODIFIER_STATE_CHANGED", key, down)
end

-- Modifier presses only matter when a click-through mode lets the modifier make frames interactive.
local function configureInteractionEvents()
    if not ns.Database.IsReady() then return end
    if ns.Database.GetSetting("clickThroughMode") == "lock" then
        Events.Unregister("MODIFIER_STATE_CHANGED")
    else
        Events.Register("MODIFIER_STATE_CHANGED", modifierChanged)
    end
end

initialize = function()
    if ns.Database.IsReady() then return end
    local ok, reason = ns.Database.Initialize()
    if not ok then
        if reason == "waiting" and not initializationTicker then
            ns:WarnOnce("CHARACTER_GUID_WAIT")
            initializationTicker = C_Timer.NewTicker(5, initialize)
        elseif reason ~= "waiting" and initializationTicker then
            initializationTicker:Cancel()
            initializationTicker = nil
        end
        return
    end
    if initializationTicker then initializationTicker:Cancel(); initializationTicker = nil end
    Events.Register("PLAYER_REGEN_ENABLED", safeUI)
    Events.Register("PLAYER_LOGOUT", logout)
    Events.Register("ZONE_CHANGED_NEW_AREA", zoneChanged)
    Events.Register("ZONE_CHANGED", zoneChanged)
    Events.Register("ZONE_CHANGED_INDOORS", zoneChanged)
    Events.Register("TIME_PLAYED_MSG", ns.PlayedTime.Receive)
    Events.Register("UPDATE_EXHAUSTION", restedXPChanged)
    Events.Register("PLAYER_UPDATE_RESTING", restedXPChanged)
    Events.Register("ITEM_DATA_LOAD_RESULT", ns.Tracking.ItemDataLoaded)
    configureTrackingEvents()
    configureInteractionEvents()
    ns:FireCallback("DATABASE_READY")
    if pendingWorld then
        local initialLogin, reloadingUI = pendingInitialLogin, pendingReload
        pendingWorld = false
        enterWorld(initialLogin, reloadingUI)
    end
end

local function addonLoaded(loadedName)
    if loadedName == "RHToolsCore" then
        C_Timer.After(0, ns.RHToolsIntegration.TryRegister)
        return
    end
    if loadedName ~= addonName then return end
    Events.Register("PLAYER_ENTERING_WORLD", enterWorld)
    initialize()
end
ns:RegisterCallback("SETTINGS_CHANGED", function(key)
    if key == "enableXPTracking" or key == "enableGoldTracking" then configureTrackingEvents() end
    if key == "clickThroughMode" then configureInteractionEvents() end
end)
Events.Register("ADDON_LOADED", addonLoaded)
