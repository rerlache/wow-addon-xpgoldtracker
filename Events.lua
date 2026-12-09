local Addon = XPGoldGained or {}
XPGoldGained = Addon

Addon.Events = Addon.Events or {}
local Events = Addon.Events

local frame = CreateFrame("Frame", "XPGoldGainedEventBus", UIParent)
local handlers = {}
local registeredEvents = {}

local function callHandlers(eventName, ...)
    local eventHandlers = handlers[eventName]
    if not eventHandlers then
        return
    end

    for index = #eventHandlers, 1, -1 do
        local handler = eventHandlers[index]
        if type(handler) == "function" then
            local ok, err = pcall(handler, eventName, ...)
            if not ok then
                print("XPGoldGained event error (" .. tostring(eventName) .. "): " .. tostring(err))
            end
        end
    end
end

frame:SetScript("OnEvent", function(_, eventName, ...)
    print("XPGoldGained DEBUG: received event=" .. tostring(eventName))
    callHandlers(eventName, ...)
end)

function Events.Register(eventName, handler)
    if type(eventName) ~= "string" or type(handler) ~= "function" then
        return false
    end

    handlers[eventName] = handlers[eventName] or {}

    for _, existingHandler in ipairs(handlers[eventName]) do
        if existingHandler == handler then
            return true
        end
    end

    table.insert(handlers[eventName], handler)

    if not registeredEvents[eventName] then
        if Addon.API and Addon.API.RegisterEvent then
            registeredEvents[eventName] = Addon.API.RegisterEvent(frame, eventName)
        else
            registeredEvents[eventName] = pcall(frame.RegisterEvent, frame, eventName)
        end
    end

    return true
end

function Events.Unregister(eventName, handler)
    local eventHandlers = handlers[eventName]
    if not eventHandlers then
        return
    end

    for index = #eventHandlers, 1, -1 do
        if eventHandlers[index] == handler then
            table.remove(eventHandlers, index)
        end
    end
end

function Events.GetFrame()
    return frame
end
