local addonName, ns = ...

local function trim(value)
    return tostring(value or ""):match("^%s*(.-)%s*$")
end

local function isValidConnectionId(value)
    value = trim(value)
    if #value ~= 36 then return false end
    return string.match(value,
        "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

local function account()
    return type(XPGoldTrackerDB) == "table" and XPGoldTrackerDB or nil
end

local function getConnectionId()
    local saved = account()
    local value = saved and saved.syncConnectionId
    return isValidConnectionId(value) and string.lower(trim(value)) or nil
end

local function fireChanged()
    ns:FireCallback("SYNC_CHANGED")
end

local function connect(value)
    value = trim(value)
    if not isValidConnectionId(value) then
        ns:Message("SYNC_INVALID_UUID")
        return false
    end
    local saved = account()
    if not saved then
        if XPGoldTrackerDB ~= nil then
            ns:Message("SYNC_DATABASE_ERROR")
            return false
        end
        saved = { schemaVersion = 1, chars = {} }
        XPGoldTrackerDB = saved
    end
    saved.syncConnectionId = string.lower(value)
    ns:Message("SYNC_ENABLED")
    fireChanged()
    return true
end

local function disconnect()
    local saved = account()
    if saved then saved.syncConnectionId = nil end
    ns:Message("SYNC_DISABLED")
    fireChanged()
    return true
end

local function reset()
    disconnect()
    ns:Message("SYNC_RESET")
    return true
end

local function status()
    local value = getConnectionId()
    if value then
        ns:Message("SYNC_STATUS_CONNECTED", value)
    else
        ns:Message("SYNC_STATUS_DISCONNECTED")
    end
    return value
end

local function route(message)
    local command = trim(message)
    local subcommand = string.lower(command)
    if subcommand == "off" or subcommand == "disconnect" then
        return disconnect()
    end
    if subcommand == "status" or subcommand == "" then
        status()
        return true
    end
    if subcommand == "reset" then
        return reset()
    end
    return connect(command)
end

ns.Sync = {
    IsValidConnectionId = isValidConnectionId,
    GetConnectionId = getConnectionId,
    Connect = connect,
    Disconnect = disconnect,
    Reset = reset,
    Status = status,
    Route = route,
}
