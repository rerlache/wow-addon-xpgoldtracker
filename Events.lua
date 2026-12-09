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
        local registered = false

        if frame and type(frame.RegisterEvent) == "function" then
            print("XPGoldGained DEBUG: registering event=" .. tostring(eventName) .. " with frame=" .. tostring(frame:GetName()))
            if Addon.API and type(Addon.API.RegisterEvent) == "function" then
                local ok, result = pcall(Addon.API.RegisterEvent, frame, eventName)
                registered = ok and result ~= false
            else
                registered = pcall(frame.RegisterEvent, frame, eventName)
                print("XPGoldGained DEBUG: event registration result=" .. tostring(registered) .. " event=" .. tostring(eventName))
            end
        end

        registeredEvents[eventName] = registered
        if not registered then
            print("XPGoldGained DEBUG: skipping unsupported event=" .. tostring(eventName))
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
