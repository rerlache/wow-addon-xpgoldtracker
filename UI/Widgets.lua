local addonName, ns = ...
local UI = { windows = {}, definitions = {} }
ns.UI = UI
local ticker

function UI.Label(parent, text, size)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    label:SetText(text or "")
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
    frame.labels = {}
    local position = ns.Database.GetFramePosition(kind)
    if not position and kind == "gold" then position = ns.Database.GetFramePosition("main") end
    if position then
        frame:SetPoint(position.point, UIParent, position.relativePoint, position.offsetX, position.offsetY)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", kind == "xp" and 200 or -200, 0)
    end
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        ns.Database.SetFramePosition(kind, {
            point = point, relativeTo = "UIParent", relativePoint = relativePoint, offsetX = x, offsetY = y,
        })
    end)
    frame.closeButton = UI.Button(frame, "×", 20, function()
        ns:SetSetting(kind == "xp" and "showXPFrame" or "showGoldFrame", false)
    end)
    frame.closeButton:SetPoint("TOPRIGHT", -3, -3)
    frame.closeButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L.CLOSE, 1, 1, 1)
        GameTooltip:Show()
    end)
    frame.closeButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return frame
end

function UI.ApplyPanel(frame, kind, minimumHeight)
    local db = ns.Database
    local width, fontSize = db.GetSetting(kind .. "FrameWidth"), db.GetSetting(kind .. "FontSize")
    frame:SetSize(width, math.max(minimumHeight, db.GetSetting(kind .. "FrameHeight")))
    frame.background:SetAlpha(1 - db.GetSetting(kind .. "FrameTransparency") / 100)
    for _, label in ipairs(frame.labels) do
        local path, _, flags = label:GetFont()
        label:SetFont(path, fontSize, flags)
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
    for _, frame in pairs(self.windows) do if frame:IsShown() then
            visible = true; break
        end end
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
ns:RegisterCallback("SETTINGS_CHANGED", function(key)
    if not ns.started then return end
    if key == "showXPFrame" or key == "showGoldFrame" then
        UI:ApplyVisibility(); return
    end
    for kind, frame in pairs(UI.windows) do
        if key:sub(1, #kind) == kind then UI.definitions[kind].apply(frame) end
    end
    UI:Refresh()
end)
