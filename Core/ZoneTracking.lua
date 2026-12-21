local addonName, ns = ...
local Zones = {}
ns.Zones = Zones
local current, since, goldRunning = "unknown", nil, false

function Zones.Refresh()
    if not ns.Database.IsReady() then return end
    local now = time()
    if since then
        ns.Database.AddZoneTime(current, math.max(0, now - since), goldRunning)
    end
    local key, name, locale = ns.API.GetZone()
    current = ns.Database.ResolveZone(key, name, locale)
    since = now
    goldRunning = ns.Database.GetSetting("enableGoldTracking") and ns.Database.IsGoldSessionRunning()
end

function Zones.Get()
    return current
end

function Zones.Stop()
    if since then Zones.Refresh() end
    since = nil
end
