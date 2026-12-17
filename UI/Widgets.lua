local addonName, ns = ...
local UI = { windows = {}, definitions = {} }
ns.UI = UI
local ticker

function UI.Label(parent, text, size)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    label:SetText(text or "")
    label.defaultFontPath = label:GetFont()
    if size then
        local path, _, flags = label:GetFont()
        label:SetFont(path, size, flags)
    end
    return label
end

function UI.Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 180, 24)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local modifierChecks = {
    ALT = function() return type(IsAltKeyDown) == "function" and IsAltKeyDown() end,
    CTRL = function() return type(IsControlKeyDown) == "function" and IsControlKeyDown() end,
    SHIFT = function() return type(IsShiftKeyDown) == "function" and IsShiftKeyDown() end,
}

function UI.IsFrameLocked(kind)
    return ns.Database.GetSetting(kind .. "FrameLocked")
end

function UI.IsInteractive(kind)
    local mode = ns.Database.GetSetting("clickThroughMode")
    if mode == "lock" then return not UI.IsFrameLocked(kind) end
    local check = modifierChecks[ns.Database.GetSetting("interactionModifier")]
    local held = check and check() and true or false
    if mode == "modifier" then return held end
    return held or not UI.IsFrameLocked(kind)
end

local function stopMoving(frame, kind)
    if not frame.moving then return end
    frame.moving = false
    frame:StopMovingOrSizing()
    local point, _, relativePoint, x, y = frame:GetPoint()
    ns.Database.SetFramePosition(kind, {
        point = point, relativeTo = "UIParent", relativePoint = relativePoint, offsetX = x, offsetY = y,
    })
end

-- Non-interactive frames ignore the mouse entirely, so clicks reach NPCs and the world behind them.
function UI.ApplyInteraction(frame, kind)
    local interactive = UI.IsInteractive(kind)
    if not interactive then stopMoving(frame, kind) end
    frame:EnableMouse(interactive)
    for _, child in ipairs(frame.mouseChildren) do child:EnableMouse(interactive) end
end

function UI.AddLockMenuEntry(rootDescription, kind)
    local key = kind .. "FrameLocked"
    rootDescription:CreateCheckbox(ns.L.LOCK_FRAME, function() return ns.Database.GetSetting(key) end,
        function() ns:SetSetting(key, not ns.Database.GetSetting(key)) end, key)
end

function UI.Panel(kind)
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:Hide()
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetAllPoints()
    frame.background:SetColorTexture(0.06, 0.07, 0.10, 1)
    frame.labels, frame.mouseChildren = {}, {}
    local position = ns.Database.GetFramePosition(kind)
    if not position and kind == "gold" then position = ns.Database.GetFramePosition("main") end
    if position then
        frame:SetPoint(position.point, UIParent, position.relativePoint, position.offsetX, position.offsetY)
    elseif kind == "xp" then
        frame:SetPoint("TOP", UIParent, "TOP", 0, -20)
    else
        frame:SetPoint("LEFT", UIParent, "LEFT", 20, 0)
    end
    -- Interactive locked frames are only possible while the modifier is held, which also allows moving them.
    frame:SetScript("OnDragStart", function(self)
        if not UI.IsInteractive(kind) then return end
        self.moving = true
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self) stopMoving(self, kind) end)
    return frame
end

function UI.ApplyPanel(frame, kind, minimumHeight)
    local db = ns.Database
    local width, fontSize = db.GetSetting(kind .. "FrameWidth"), db.GetSetting(kind .. "FontSize")
    local fontPath = ns.Constants.FontPaths[db.GetSetting(kind .. "Font")]
    frame:SetSize(width, math.max(minimumHeight, db.GetSetting(kind .. "FrameHeight")))
    frame.background:SetAlpha(1 - db.GetSetting(kind .. "FrameTransparency") / 100)
    for _, label in ipairs(frame.labels) do
        local path, _, flags = label:GetFont()
        path = fontPath or label.defaultFontPath or path
        if not pcall(label.SetFont, label, path, fontSize, flags) then
            ns:WarnOnce("FONT_ERROR", path)
            label:SetFont(label.defaultFontPath, fontSize, flags)
        end
        label:SetWidth(width - 24)
    end
    return width, fontSize
end

function UI:Refresh()
    if not ns.started then return end
    local snapshot = ns:GetSnapshot()
    if not snapshot then return end
    for kind, frame in pairs(self.windows) do
        if frame:IsShown() then
            local definition = self.definitions[kind]
            definition.render(frame, snapshot)
            definition.clocks(frame, snapshot)
        end
    end
end

local function updateClocks()
    local snapshot = ns:GetSnapshot()
    if not snapshot then return end
    for kind, frame in pairs(UI.windows) do
        if frame:IsShown() then UI.definitions[kind].clocks(frame, snapshot) end
    end
end

function UI:UpdateTicker()
    local visible = false
    for _, frame in pairs(self.windows) do
        if frame:IsShown() then
            visible = true; break
        end
    end
    if visible and not ticker then ticker = C_Timer.NewTicker(1, updateClocks) end
    if not visible and ticker then
        ticker:Cancel(); ticker = nil
    end
end

function UI:RegisterWindow(kind, factory, apply, render, clocks)
    self.definitions[kind] = { factory = factory, apply = apply, render = render, clocks = clocks }
end

function UI:ApplyVisibility()
    if not ns.started then return end
    for kind, definition in pairs(self.definitions) do
        local show = ns.Database.GetSetting(kind == "xp" and "showXPFrame" or "showGoldFrame")
        local frame = self.windows[kind]
        if show and not frame then
            frame = definition.factory()
            self.windows[kind] = frame
            definition.apply(frame)
            UI.ApplyInteraction(frame, kind)
            frame:SetScript("OnShow", function() UI:UpdateTicker() end)
            frame:SetScript("OnHide", function() UI:UpdateTicker() end)
        end
        if frame then frame:SetShown(show) end
    end
    self:UpdateTicker()
    self:Refresh()
end

ns:RegisterCallback("WORLD_READY", function() UI:ApplyVisibility() end)
ns:RegisterCallback("TRACKING_CHANGED", function() UI:Refresh() end)
ns:RegisterCallback("SESSION_CHANGED", function() UI:Refresh() end)
ns:RegisterCallback("PLAYED_TIME_CHANGED", function() UI:Refresh() end)
local interactionSettings = {
    clickThroughMode = true, interactionModifier = true, xpFrameLocked = true, goldFrameLocked = true,
}
local function applyAllInteraction()
    for kind, frame in pairs(UI.windows) do UI.ApplyInteraction(frame, kind) end
end
ns:RegisterCallback("MODIFIER_STATE_CHANGED", applyAllInteraction)
ns:RegisterCallback("SETTINGS_CHANGED", function(key)
    if not ns.started then return end
    if interactionSettings[key] then
        applyAllInteraction(); return
    end
    if key == "showXPFrame" or key == "showGoldFrame" then
        UI:ApplyVisibility(); return
    end
    for kind, frame in pairs(UI.windows) do
        if key:sub(1, #kind) == kind then UI.definitions[kind].apply(frame) end
    end
    UI:Refresh()
end)
