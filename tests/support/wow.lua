-- Isolated WoW simulation. Intentionally implements only APIs used by this addon.
-- Standalone Lua provides these; WoW's editor annotations intentionally omit them.
---@diagnostic disable-next-line: undefined-global
local io, loadfile = io, loadfile
local hostTable = rawget(_G, "table")
local hostMath = rawget(_G, "math")
local unpackCompat = rawget(_G, "unpack") or (hostTable and rawget(hostTable, "unpack"))
local atan2Compat = rawget(hostMath, "atan2")
if not atan2Compat then
    atan2Compat = function(y, x)
        if x > 0 then return math.atan(y / x) end
        if x < 0 and y >= 0 then return math.atan(y / x) + math.pi end
        if x < 0 and y < 0 then return math.atan(y / x) - math.pi end
        if x == 0 and y > 0 then return math.pi / 2 end
        if x == 0 and y < 0 then return -math.pi / 2 end
        return 0
    end
    rawset(hostMath, "atan2", atan2Compat)
end
local Mock = {}
Mock.Worlds = {}

function Mock.New(saved, options)
    options = options or {}
    local world = {
        now = 10000,
        money = 1000,
        xp = 900,
        xpMax = 1000,
        level = 10,
        guid = "Player-1-00000001",
        playerName = "Tester",
        realm = "Forever",
        zone = options.zone,
        zoneName = options.zoneName,
        frames = {},
        timers = {},
        messages = {},
        errors = {},
        registrations = {},
        combat = false,
        locale = options.locale or "enUS",
        requests = 0,
        itemCounts = {},
        items = {},
        itemRequests = {},
        installedAddons = options.installedAddons or {},
    }
    Mock.Worlds[#Mock.Worlds + 1] = world
    -- Dynamic, isolated globals, not Blizzard's annotated _G table.
    ---@type any
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.unpack = unpackCompat
    env.XPGoldTracker = nil
    env.XPGoldDB = options.legacy
    env.XPGoldTrackerDB = options.account or (saved and {
        schemaVersion = 1, chars = { ["Player-1-00000001"] = saved },
    })
    env.SlashCmdList = {}
    env.time = function() return world.now end
    env.GetTime = env.time
    env.GetLocale = function() return world.locale end
    env.GetMoney = function() return world.money end
    env.UnitXP = function() return world.xp end
    env.UnitXPMax = function() return world.xpMax end
    env.GetXPExhaustion = function() return world.restedXP end
    env.UnitLevel = function() return world.level end
    env.UnitName = function() return world.playerName end
    env.UnitFullName = function() return world.playerName, world.playerLastName end
    env.UnitGUID = function() return world.guid end
    env.GetRealmName = function() return world.realm end
    env.UnitFactionGroup = function() return "Alliance", "Alliance" end
    env.UnitRace = function() return "Human", "Human" end
    env.C_Map = { GetBestMapForUnit = function() return world.zone end }
    env.GetRealZoneText = function() return world.zoneName end
    env.GetMaxPlayerLevel = function() return 60 end
    env.RequestTimePlayed = function() world.requests = world.requests + 1 end
    env.C_Item = {
        GetItemCount = function(itemID) return world.itemCounts[itemID] or 0 end,
        GetItemInfo = function(itemID)
            local item = world.items[itemID]
            if not item then return nil end
            return item.name, item.link, item.quality or 1, 1, 1, "Trade Goods", "", 20, "", "",
                item.sellPrice, nil, nil, item.bindType
        end,
        RequestLoadItemDataByID = function(itemID) world.itemRequests[#world.itemRequests + 1] = itemID end,
    }
    env.C_AddOns = {
        GetAddOnInfo = function(name) return world.installedAddons[name] and name or nil end,
        GetAddOnMetadata = function(name, field)
            if name == "XPGoldTracker" and field == "Version" then return world.addonVersion end
        end,
    }
    world.addonVersion = "9.9.9"
    env.GetBuildInfo = function() return "1.60.1", "12345", "Dec 1 2026", 16001 end
    env.UnitClass = function() return "Krieger", "WARRIOR", 1 end
    env.LOOT_ITEM_SELF = "You receive loot: %s."
    env.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
    env.LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
    env.LOOT_ITEM_PUSHED_SELF_MULTIPLE = "You receive item: %sx%d."
    if world.locale == "deDE" then
        env.COMBATLOG_XPGAIN_FIRSTPERSON = "%s stirbt, Ihr bekommt %d Erfahrung."
        env.COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = "%s stirbt, Ihr bekommt %d Erfahrung. (+%d Gruppenbonus)"
        env.COMBATLOG_XPGAIN_EXHAUSTION1 = "%s stirbt, Ihr bekommt %d Erfahrung. (%s EP-Bonus durch %s)"
    else
        env.COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
        env.COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = "%s dies, you gain %d experience. (+%d group bonus)"
        env.COMBATLOG_XPGAIN_EXHAUSTION1 = "%s dies, you gain %d experience. (%s exp %s bonus)"
    end
    env.InCombatLockdown = function() return world.combat end
    world.modifiers = {}
    env.IsAltKeyDown = function() return world.modifiers.ALT == true end
    env.IsShiftKeyDown = function() return world.modifiers.SHIFT == true end
    env.IsControlKeyDown = function() return world.modifiers.CTRL == true end
    env.GameMenuEscPriority = { AddOn = 8 }
    env.RegisterGameMenuEscHandler = function(priority, handler)
        assert(priority == env.GameMenuEscPriority.AddOn)
        world.escapeHandler = handler
    end
    function world:PressEscape()
        if self.escapeHandler and self.escapeHandler() then return end
        self.gameMenuShown = true
    end
    env.GetCursorPosition = function() return 104, 0 end
    env.issecretvalue = function(value) return world.secret ~= nil and value == world.secret end
    env.print = function(...) world.messages[#world.messages + 1] = table.concat({ ... }, " ") end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) world.messages[#world.messages + 1] = text end }
    env.geterrorhandler = function()
        return function(err) world.errors[#world.errors + 1] = err end
    end

    local methods = {}
    function methods:SetScript(event, handler) self.scripts[event] = handler end

    function methods:GetScript(event) return self.scripts[event] end

    function methods:HookScript(event, handler)
        local previous = self.scripts[event]
        self.scripts[event] = function(...)
            if previous then previous(...) end
            handler(...)
        end
    end

    function methods:RegisterEvent(event)
        assert(self.scripts.OnEvent, "OnEvent must be set before RegisterEvent")
        if options.failEvent == event then error("event unavailable") end
        self.events[event] = true
        world.registrations[event] = (world.registrations[event] or 0) + 1
    end

    function methods:UnregisterEvent(event) self.events[event] = nil end

    function methods:SetPoint(...) self.point = { ... } end

    function methods:GetPoint() return unpackCompat(self.point or { "CENTER", env.UIParent, "CENTER", 0, 0 }) end

    function methods:ClearAllPoints() self.point = nil end

    function methods:SetSize(w, h) self.width, self.height = w, h end

    function methods:SetWidth(w) self.width = w end

    function methods:SetHeight(h) self.height = h end

    function methods:GetWidth() return self.width or 600 end

    function methods:GetHeight() return self.height or 400 end

    function methods:GetLeft() return 0 end

    function methods:GetCenter() return 0, 0 end

    function methods:GetEffectiveScale() return 1 end

    function methods:GetName() return self.name end

    function methods:GetParent() return self.parent end

    function methods:SetText(text) self.text = text end

    function methods:SetJustifyH(justify) self.justify = justify end

    function methods:GetText() return self.text end
    function methods:GetUnboundedStringWidth()
        return #(self.text or "") * (self.font and self.font[2] or 12) * 0.6
    end

    function methods:SetChecked(value) self.checked = value end

    function methods:GetChecked() return self.checked end

    function methods:SetMinMaxValues(low, high) self.low, self.high = low, high end

    function methods:SetValue(value)
        local changed = self.value ~= value
        self.value = value
        if changed and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
    end

    function methods:GetValue() return self.value end

    function methods:Show()
        if self.shown then return end
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end

    function methods:Hide()
        if not self.shown then return end
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end

    function methods:IsShown() return self.shown end

    function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end

    function methods:SetShown(value) if value then self:Show() else self:Hide() end end

    function methods:SetFont(path, size, flags)
        if options.failFont == path then error("font unavailable") end
        self.font = { path, size, flags }
    end

    function methods:GetFont() return unpackCompat(self.font or { "font.ttf", 12, "" }) end

    function methods:GetRegions() return unpackCompat(self.regions) end

    function methods:SetAlpha(alpha) self.alpha = alpha end
    function methods:Enable() self.enabled = true end
    function methods:Disable() self.enabled = false end
    function methods:SetupMenu(generator) self.menuGenerator = generator end
    function methods:OverrideText(text) self.text = text end
    local newMenu
    function methods:GenerateMenu()
        local menu = newMenu(self)
        self.menuGenerator(self, menu)
        self.menu = menu
    end

    local function noop() end
    for _, name in ipairs({
        "SetAllPoints", "SetColorTexture", "SetTexture", "SetTexCoord", "SetVertexColor",
        "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetMovable",
        "RegisterForDrag", "RegisterForClicks", "SetClampedToScreen",
        "StartMoving", "StopMovingOrSizing", "SetFontObject", "SetAutoFocus", "SetNumeric",
        "ClearFocus", "SetValueStep", "SetObeyStepOnDrag", "SetThumbTexture", "SetOrientation",
        "SetWordWrap", "SetTextColor", "SetOwner", "AddLine",
        "SetNormalTexture", "SetHighlightTexture", "SetFrameStrata", "SetDrawLayer",
        "SetStatusBarTexture", "SetStatusBarColor", "SetTitle", "SetPortraitToAsset",
        "SetMultiLine", "SetMaxLetters", "SetScrollChild",
    }) do methods[name] = noop end
    function methods:SetFocus() world.focused = self end
    function methods:EnableMouse(enabled) self.mouseEnabled = enabled end
    function methods:StartMoving() self.isMoving = true end
    function methods:StopMovingOrSizing() self.isMoving = false end
    function methods:SetFrameLevel(level) self.frameLevel = level end
    function methods:GetFrameLevel() return self.frameLevel or 1 end
    function methods:HighlightText() self.highlighted = true end
    local function create(kind, name, parent)
        local frame = setmetatable({
            kind = kind,
            name = name,
            parent = parent,
            shown = true,
            scripts = {},
            events = {},
            regions = {},
        }, { __index = methods })
        world.frames[#world.frames + 1] = frame
        if name then env[name] = frame end
        return frame
    end
    function methods:CreateTexture(name)
        local r = create("Texture", name, self); self.regions[#self.regions + 1] = r; return r
    end

    function methods:CreateFontString(name)
        local r = create("FontString", name, self); self.regions[#self.regions + 1] = r; return r
    end

    env.CreateFrame = create
    env.UIParent = create("Frame", "UIParent")
    env.Minimap = create("Frame", "Minimap", env.UIParent)
    env.GameTooltip = create("Frame", "GameTooltip", env.UIParent)
    function env.GameTooltip:SetOwner(owner, anchor)
        self.owner, self.anchor, self.lines = owner, anchor, {}
    end
    function env.GameTooltip:AddLine(text)
        self.lines[#self.lines + 1] = text
    end
    env.SettingsPanel = create("Frame", "SettingsPanel", env.UIParent)
    env.SettingsPanel:Hide()
    env.HideUIPanel = function(panel) panel:Hide() end
    env.MenuUtil = {}
    newMenu = function(owner)
        local menu = { buttons = {}, checkboxes = {}, entries = {}, owner = owner, enabled = true }
        function menu:SetEnabled(value) self.enabled = value end
        function menu:CreateButton(text, callback)
            local entry = newMenu(owner)
            entry.kind, entry.text, entry.callback = "button", text, callback
            self.buttons[#self.buttons + 1] = entry
            self.entries[#self.entries + 1] = entry
            return entry
        end
        function menu:CreateCheckbox(text, isSelected, onSelect, value)
            local entry = { kind = "checkbox", text = text, isSelected = isSelected, onSelect = onSelect, value = value }
            function entry.SetEnabled(entrySelf, enabled) entrySelf.enabled = enabled end
            self.checkboxes[#self.checkboxes + 1] = entry
            self.entries[#self.entries + 1] = entry
            return entry
        end
        function menu:CreateRadio(text, isSelected, selectValue, value)
            self.entries[#self.entries + 1] = {
                text = text, isSelected = isSelected, selectValue = selectValue, value = value,
            }
        end
        function menu:CreateTitle(text)
            self.entries[#self.entries + 1] = { kind = "title", text = text }
        end
        function menu:CreateDivider()
            self.entries[#self.entries + 1] = { kind = "divider" }
        end
        return menu
    end
    function env.MenuUtil.CreateContextMenu(owner, generator)
        local menu = newMenu(owner)
        generator(owner, menu)
        world.contextMenu = menu
    end

    env.C_Timer = {}
    function env.C_Timer.NewTicker(interval, callback)
        local timer = { interval = interval, callback = callback, due = world.now + interval }
        function timer:Cancel() self.cancelled = true end

        world.timers[#world.timers + 1] = timer
        return timer
    end

    function env.C_Timer.After(delay, callback)
        local timer = env.C_Timer.NewTicker(delay, callback)
        timer.once = true
    end

    local categories = {}
    env.Settings = {}
    function env.Settings.RegisterCanvasLayoutCategory(panel, name)
        assert(not world.combat, "Settings registration in combat")
        local category = { panel = panel, name = name, id = #categories + 1 }
        function category:GetID() return self.id end

        categories[#categories + 1] = category
        return category
    end

    function env.Settings.RegisterCanvasLayoutSubcategory(_, panel, name)
        return env.Settings.RegisterCanvasLayoutCategory(panel, name)
    end

    env.Settings.RegisterAddOnCategory = noop
    function env.Settings.OpenToCategory(id)
        assert(not world.combat, "Settings opened in combat")
        world.openedCategory = id
        env.SettingsPanel:Show()
        categories[id].panel:Show()
    end

    world.categories = categories
    world.env = env
    world.ns = {}
    function world:Data()
        local account = env.XPGoldTrackerDB
        return account and account.chars and account.chars[self.guid]
    end
    function world:Load()
        for line in io.lines("XPGoldTracker.toc") do
            local path = line:match("^%s*([^#%s].-)%s*$")
            if path then
                path = path:gsub("\\", "/")
                local chunk = assert(loadfile(path))
                if type(setfenv) == "function" then
                    setfenv(chunk, env)("XPGoldTracker", self.ns)
                else
                    local compatible = assert(loadfile(path, "t", env))
                    compatible("XPGoldTracker", self.ns)
                end
            end
        end
        return self
    end

    function world:Fire(event, ...)
        for _, frame in ipairs(self.frames) do
            if frame.events[event] then frame.scripts.OnEvent(frame, event, ...) end
        end
    end

    function world:Start(reloading)
        self:Fire("ADDON_LOADED", "XPGoldTracker")
        self:Fire("PLAYER_LOGIN")
        self:Fire("PLAYER_ENTERING_WORLD", not reloading, reloading or false)
        return self
    end

    function world:Tick(seconds)
        self.now = self.now + seconds
        local count = #self.timers
        for i = 1, count do
            local timer = self.timers[i]
            if not timer.cancelled and timer.due <= self.now then
                if timer.once then timer.cancelled = true end
                timer.due = self.now + timer.interval
                timer.callback()
            end
        end
        for _, frame in ipairs(self.frames) do
            if frame:IsVisible() and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, seconds) end
        end
    end

    return world
end

return Mock
