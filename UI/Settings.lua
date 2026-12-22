local addonName, ns = ...
local UI = ns.UI
local category, pending = nil, false
local pages = {}
if type(StaticPopupDialogs) == "table" then
    StaticPopupDialogs.XPGOLDTRACKER_RESET_CONNECTION = {
        text = ns.L.RESET_CONNECTION_CONFIRM,
        button1 = ns.L.RESET_CONNECTION_CONFIRM_ACCEPT,
        button2 = ns.L.CANCEL,
        OnAccept = function() ns.Sync.Reset() end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
end
local moduleCheckboxes = {
    { "enableXPTracking", "TRACK_XP" }, { "enableGoldTracking", "TRACK_GOLD" },
}
local generalCheckboxes = { { "enableDebugLogging", "DEBUG" }, { "hideMinimapButton", "HIDE_MINIMAP" } }
local sliders = {
    { "FrameWidth", "WIDTH" }, { "FrameHeight", "HEIGHT" },
    { "FontSize",   "FONT_SIZE" }, { "FrameTransparency", "TRANSPARENCY" },
}

local function tooltip(target, labelKey)
    target:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L[labelKey], 1, 0.82, 0)
        GameTooltip:AddLine(ns.L[labelKey .. "_TOOLTIP"], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    target:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function tooltipLabel(parent, anchor, labelKey, width, height)
    local area = CreateFrame("Frame", nil, parent)
    area:SetPoint("TOPLEFT", anchor, "TOPLEFT")
    area:SetSize(width, height)
    area:EnableMouse(true)
    tooltip(area, labelKey)
    return area
end

local function checkbox(parent, key, labelKey, y, addon, x, width)
    width = width or 480
    local control = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    control:SetSize(26, 26)
    control:SetPoint("TOPLEFT", x or 20, y)
    local label = UI.Label(control, ns.L[labelKey])
    label:SetPoint("LEFT", control, "RIGHT", 4, 0)
    label:SetWidth(width)
    tooltip(control, labelKey)
    control.tooltipLabel = tooltipLabel(parent, label, labelKey, width, 26)
    control:SetScript("OnClick", function(self)
        if not addon or ns.API.IsAddonInstalled(addon) then ns:SetSetting(key, not not self:GetChecked()) end
    end)
    control.sync = function()
        local available = not addon or ns.API.IsAddonInstalled(addon)
        control:SetChecked(available and ns.Database.GetSetting(key))
        if available then control:Enable() else control:Disable() end
        control:SetAlpha(available and 1 or 0.4)
    end
    return control
end

local function slider(parent, key, labelKey, y, enabledKey)
    local rule = ns.Constants.Settings[key]
    local control = CreateFrame("Slider", nil, parent)
    control:SetOrientation("HORIZONTAL")
    control:SetSize(300, 18)
    control:SetPoint("TOPLEFT", 24, y - 24)
    control:SetMinMaxValues(rule.min, rule.max)
    control:SetValueStep(rule.step)
    control:SetObeyStepOnDrag(true)
    control:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local track = control:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(6)
    track:SetColorTexture(0.25, 0.30, 0.38, 1)
    local label = UI.Label(parent, ns.L[labelKey])
    label:SetPoint("TOPLEFT", 24, y)
    tooltip(control, labelKey)
    control.tooltipLabel = tooltipLabel(parent, label, labelKey, 300, 20)
    local value = UI.Label(control)
    value:SetPoint("LEFT", control, "RIGHT", 14, 0)
    local syncing = false
    control.sync = function()
        syncing = true
        local current = ns.Database.GetSetting(key)
        control:SetValue(current)
        value:SetText(tostring(current))
        local enabled = ns.Database.GetSetting(enabledKey)
        if enabled then control:Enable() else control:Disable() end
        control:SetAlpha(enabled and 1 or 0.4)
        label:SetAlpha(enabled and 1 or 0.4)
        syncing = false
    end
    control:SetScript("OnValueChanged", function(_, newValue)
        if syncing then return end
        ns:SetSetting(key, newValue)
        control.sync()
    end)
    return control
end

local function syncPage(page)
    if not page.controls then return end
    for _, control in ipairs(page.controls) do control.sync() end
end

local function goldMenu(parent, labelKey, x, builder)
    local control = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    control:SetSize(235, 24)
    control:SetPoint("TOPLEFT", x, -198)
    control:SetupMenu(function(_, root) builder(root) end)
    control:OverrideText(ns.L[labelKey])
    tooltip(control, labelKey)
    return control
end

local function fontDropdown(parent, kind, y, enabledKey)
    local key = kind .. "Font"
    local label = UI.Label(parent, ns.L.FONT)
    label:SetPoint("TOPLEFT", 360, y)
    local control = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    control:SetSize(175, 24)
    control:SetPoint("TOPLEFT", 360, y - 24)
    tooltip(control, "FONT")
    control.tooltipLabel = tooltipLabel(parent, label, "FONT", 175, 20)
    control:SetupMenu(function(_, root)
        for _, font in ipairs(ns.Constants.FontChoices) do
            root:CreateRadio(ns.L[font.label], function(value)
                return ns.Database.GetSetting(key) == value
            end, function(value)
                ns:SetSetting(key, value)
            end, font.id)
        end
    end)
    control.sync = function()
        local selected = ns.Database.GetSetting(key)
        for _, font in ipairs(ns.Constants.FontChoices) do
            if font.id == selected then control:OverrideText(ns.L[font.label]); break end
        end
        local enabled = ns.Database.GetSetting(enabledKey)
        if enabled then control:Enable() else control:Disable() end
        control:SetAlpha(enabled and 1 or 0.4)
        label:SetAlpha(enabled and 1 or 0.4)
    end
    return control
end

local function choiceDropdown(parent, key, labelKey, choices, x, y, enabled)
    local label = UI.Label(parent, ns.L[labelKey])
    label:SetPoint("TOPLEFT", x, y)
    local control = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    control:SetSize(235, 24)
    control:SetPoint("TOPLEFT", x, y - 20)
    tooltip(control, labelKey)
    control.tooltipLabel = tooltipLabel(parent, label, labelKey, 235, 20)
    control:SetupMenu(function(_, root)
        for _, choice in ipairs(choices) do
            root:CreateRadio(ns.L[choice.label], function(value)
                return ns.Database.GetSetting(key) == value
            end, function(value)
                ns:SetSetting(key, value)
            end, choice.id)
        end
    end)
    control.sync = function()
        local selected = ns.Database.GetSetting(key)
        for _, choice in ipairs(choices) do
            if choice.id == selected then control:OverrideText(ns.L[choice.label]); break end
        end
        local active = not enabled or enabled()
        if active then control:Enable() else control:Disable() end
        control:SetAlpha(active and 1 or 0.4)
        label:SetAlpha(active and 1 or 0.4)
    end
    return control
end

local clickThroughChoices = {
    { id = "both", label = "CLICK_THROUGH_BOTH" },
    { id = "lock", label = "CLICK_THROUGH_LOCK" },
    { id = "modifier", label = "CLICK_THROUGH_MODIFIER" },
}
local modifierChoices = {
    { id = "ALT", label = "MODIFIER_ALT" },
    { id = "CTRL", label = "MODIFIER_CTRL" },
    { id = "SHIFT", label = "MODIFIER_SHIFT" },
}
local interactionHints = { lock = "INTERACTION_HINT_LOCK", modifier = "INTERACTION_HINT_MODIFIER", both = "INTERACTION_HINT_BOTH" }

local function interactionHint(parent, y)
    local hint = UI.Label(parent, "")
    hint:SetPoint("TOPLEFT", 24, y)
    hint:SetWidth(500); hint:SetWordWrap(true)
    hint.sync = function()
        local key = ns.Database.GetSetting("interactionModifier")
        local modifierName = ns.L["MODIFIER_" .. key]
        hint:SetText(ns.L[interactionHints[ns.Database.GetSetting("clickThroughMode")]]:format(modifierName, modifierName))
    end
    return hint
end

local function buildPage(page)
    if page.controls then
        syncPage(page); return
    end
    page.controls = {}
    local title = UI.Label(page, ns.L.TITLE .. " — " .. ns.L[page.titleKey], 18)
    title:SetPoint("TOPLEFT", 24, -16)
    if page.kind == "general" then
        local heading = UI.Label(page, ns.L.MODULES_HEADER)
        heading:SetPoint("TOPLEFT", 24, -55)
        heading:SetTextColor(1, 0.82, 0.35)
        for index, entry in ipairs(moduleCheckboxes) do
            page.controls[#page.controls + 1] = checkbox(page, entry[1], entry[2], -78 - (index - 1) * 34)
        end
        for index, entry in ipairs(generalCheckboxes) do
            page.controls[#page.controls + 1] = checkbox(page, entry[1], entry[2], -175 - (index - 1) * 34)
        end
        local hint = UI.Label(page, ns.L.SESSION_HINT)
        hint:SetPoint("TOPLEFT", 24, -285)
        hint:SetWidth(500); hint:SetWordWrap(true)
        local reset = UI.Button(page, ns.L.RESET_GOLD, 200, function() ns:ResetGoldSession() end)
        reset:SetPoint("TOPLEFT", 24, -350)
        tooltip(reset, "RESET_GOLD")
        local feedback = UI.Button(page, ns.L.FEEDBACK_BUTTON, 220, function() UI:OpenFeedback("bug") end)
        feedback:SetPoint("TOPLEFT", 240, -350)
        tooltip(feedback, "FEEDBACK_BUTTON")
        page.feedbackButton = feedback
        local interaction = UI.Label(page, ns.L.FRAME_INTERACTION_HEADER)
        interaction:SetPoint("TOPLEFT", 24, -395)
        interaction:SetTextColor(1, 0.82, 0.35)
        page.clickThroughDropdown = choiceDropdown(page, "clickThroughMode", "CLICK_THROUGH_MODE",
            clickThroughChoices, 24, -418)
        page.modifierDropdown = choiceDropdown(page, "interactionModifier", "INTERACTION_MODIFIER",
            modifierChoices, 280, -418, function() return ns.Database.GetSetting("clickThroughMode") ~= "lock" end)
        page.interactionHint = interactionHint(page, -472)
        page.controls[#page.controls + 1] = page.clickThroughDropdown
        page.controls[#page.controls + 1] = page.modifierDropdown
        page.controls[#page.controls + 1] = page.interactionHint
    elseif page.kind == "sync" then
        local heading = UI.Label(page, ns.L.WEB_SYNC_HEADER)
        heading:SetPoint("TOPLEFT", 24, -55)
        heading:SetTextColor(1, 0.82, 0.35)
        local statusLabel = UI.Label(page, ns.L.CONNECTION_STATUS)
        statusLabel:SetPoint("TOPLEFT", 24, -95)
        page.syncStatus = UI.Label(page, "")
        page.syncStatus:SetPoint("TOPLEFT", 24, -118)
        local idLabel = UI.Label(page, ns.L.CONNECTION_ID)
        idLabel:SetPoint("TOPLEFT", 24, -160)
        page.connectionId = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
        page.connectionId:SetSize(420, 22)
        page.connectionId:SetPoint("TOPLEFT", 24, -182)
        page.connectionId:SetAutoFocus(false)
        page.connectionId:SetMaxLetters(36)
        page.connectionId:SetScript("OnEscapePressed", page.connectionId.ClearFocus)
        page.connectionId:SetScript("OnEnterPressed", function(self)
            ns.Sync.Connect(self:GetText())
            self:ClearFocus()
        end)
        page.connectButton = UI.Button(page, ns.L.CONNECT, 120, function()
            ns.Sync.Connect(page.connectionId:GetText())
            page.connectionId:ClearFocus()
        end)
        page.connectButton:SetPoint("TOPLEFT", 24, -220)
        page.disconnectButton = UI.Button(page, ns.L.DISCONNECT, 120, function()
            ns.Sync.Disconnect()
        end)
        page.disconnectButton:SetPoint("TOPLEFT", 154, -220)
        page.resetButton = UI.Button(page, ns.L.RESET_CONNECTION, 180, function()
            if StaticPopup_Show then
                StaticPopup_Show("XPGOLDTRACKER_RESET_CONNECTION")
            else
                ns.Sync.Reset()
            end
        end)
        page.resetButton:SetPoint("TOPLEFT", 284, -220)
        page.syncStatus.sync = function()
            local value = ns.Sync.GetConnectionId()
            page.syncStatus:SetText(value and ns.L.CONNECTION_STATUS_CONNECTED or ns.L.CONNECTION_STATUS_DISCONNECTED)
            if value and page.connectionId:GetText() == "" then page.connectionId:SetText(value) end
            page.resetButton:Enable()
            if not value then page.disconnectButton:Disable()
            else page.disconnectButton:Enable() end
        end
        page.controls[#page.controls + 1] = page.syncStatus
    else
        local enabledKey = page.kind == "xp" and "enableXPTracking" or "enableGoldTracking"
        local showKey = page.kind == "xp" and "showXPFrame" or "showGoldFrame"
        local trackLabel = page.kind == "xp" and "TRACK_XP" or "TRACK_GOLD"
        local showLabel = page.kind == "xp" and "SHOW_XP" or "SHOW_GOLD"
        page.controls[#page.controls + 1] = checkbox(page, enabledKey, trackLabel, -55)
        page.controls[#page.controls + 1] = checkbox(page, showKey, showLabel, -89, nil, 20, 230)
        local offset, step, hintY = 0, 78, -440
        if page.kind == "gold" then
            page.controls[#page.controls + 1] = checkbox(page, "useAuctionator", "USE_AUCTIONATOR", -123, "Auctionator")
            page.controls[#page.controls + 1] = checkbox(page, "useTSM", "USE_TSM", -157, "TradeSkillMaster")
            page.displayMenu = goldMenu(page, "DISPLAY_INFO", 24, UI.BuildGoldDisplayMenu)
            page.priceMenu = goldMenu(page, "PRICE_SOURCES", 270, UI.BuildGoldPriceMenu)
            offset, step, hintY = 115, 62, -503
        end
        for index, entry in ipairs(sliders) do
            page.controls[#page.controls + 1] = slider(page, page.kind .. entry[1], entry[2], -135 - offset - (index - 1) * step, enabledKey)
        end
        page.fontDropdown = fontDropdown(page, page.kind, -135 - offset, enabledKey)
        page.controls[#page.controls + 1] = page.fontDropdown
        page.lockCheckbox = checkbox(page, page.kind .. "FrameLocked", "LOCK_FRAME", -89, nil, 290, 230)
        page.controls[#page.controls + 1] = page.lockCheckbox
        local hint = UI.Label(page, ns.L.TRANSPARENCY_HINT)
        hint:SetPoint("TOPLEFT", 24, hintY)
        hint:SetWidth(500); hint:SetWordWrap(true)
    end
    syncPage(page)
end

local function makePage(kind, titleKey, parent)
    local page = CreateFrame("Frame", nil, parent) -- Lightweight shell; controls are lazy.
    page:Hide()
    page.kind, page.titleKey = kind, titleKey
    page:SetScript("OnShow", buildPage)
    pages[#pages + 1] = page
    return page
end

local function register()
    if category then return end
    if InCombatLockdown() then
        pending = true; return
    end
    if not Settings or type(Settings.RegisterCanvasLayoutCategory) ~= "function"
        or type(Settings.RegisterCanvasLayoutSubcategory) ~= "function" then
        ns:WarnOnce("OPTIONS_UNAVAILABLE")
        return
    end
    pending = false
    local ok, err = pcall(function()
        local general = makePage("general", "GENERAL")
        category = Settings.RegisterCanvasLayoutCategory(general, ns.L.TITLE)
        Settings.RegisterCanvasLayoutSubcategory(category, makePage("xp", "XP_FRAME"), ns.L.XP_FRAME)
        Settings.RegisterCanvasLayoutSubcategory(category, makePage("gold", "GOLD_FRAME"), ns.L.GOLD_FRAME)
        Settings.RegisterCanvasLayoutSubcategory(category, makePage("sync", "WEB_SYNC_HEADER"), ns.L.WEB_SYNC_HEADER)
        Settings.RegisterAddOnCategory(category)
    end)
    if not ok then
        category = nil
        ns:WarnOnce("OPTIONS_ERROR", tostring(err))
    end
end

function UI:OpenOptions()
    if InCombatLockdown() then
        ns:Message("COMBAT_OPTIONS"); return
    end
    register()
    if category and type(Settings.OpenToCategory) == "function" then
        Settings.OpenToCategory(category:GetID())
    else
        ns:WarnOnce("OPTIONS_UNAVAILABLE")
    end
end

local optionsWindow, selectedPage

local function selectPage(index)
    selectedPage = index
    for pageIndex, page in ipairs(optionsWindow.pages) do
        page:SetShown(pageIndex == index)
        if pageIndex == index then syncPage(page) end
    end
end

local function createOptionsWindow()
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:Hide()
    frame:SetSize(720, 650)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    frame:SetBackdropColor(0.06, 0.07, 0.10, 0.98)
    local title = UI.Label(frame, ns.L.TITLE, 18)
    title:SetPoint("TOPLEFT", 20, -14)
    frame.pages, frame.tabs = {}, {}
    local pageTypes = {
        { "general", "GENERAL" }, { "xp", "XP_FRAME" }, { "gold", "GOLD_FRAME" },
        { "sync", "WEB_SYNC_HEADER" },
    }
    for index, entry in ipairs(pageTypes) do
        local pageIndex = index
        local page = makePage(entry[1], entry[2], frame)
        page:SetPoint("TOPLEFT", frame, "TOPLEFT", 150, -40)
        page:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 40)
        frame.pages[index] = page
        local tab = UI.Button(frame, ns.L[entry[2]], 125, function() selectPage(pageIndex) end)
        tab:SetPoint("TOPLEFT", 14, -52 - (index - 1) * 34)
        frame.tabs[index] = tab
    end
    frame.closeButton = UI.Button(frame, ns.L.CLOSE, 100, function() frame:Hide() end)
    frame.closeButton:SetPoint("BOTTOMRIGHT", -18, 14)
    RegisterGameMenuEscHandler(GameMenuEscPriority.AddOn, function()
        if not frame:IsShown() then return false end
        frame:Hide()
        return true
    end)
    return frame
end

function UI:OpenAddonOptions()
    if InCombatLockdown() then
        ns:Message("COMBAT_OPTIONS"); return
    end
    if not optionsWindow then
        optionsWindow = createOptionsWindow()
        self.optionsWindow = optionsWindow
    end
    optionsWindow:Show()
    selectPage(selectedPage or 1)
end

function UI:ToggleOptions()
    if optionsWindow and optionsWindow:IsShown() then
        optionsWindow:Hide()
    else
        self:OpenAddonOptions()
    end
end

ns:RegisterCallback("DATABASE_READY", register)
ns:RegisterCallback("SAFE_UI_READY", function() if pending then register() end end)
ns:RegisterCallback("OPEN_OPTIONS", function() UI:OpenAddonOptions() end)
ns:RegisterCallback("TOGGLE_OPTIONS", function() UI:ToggleOptions() end)
ns:RegisterCallback("SETTINGS_CHANGED", function()
    for _, page in ipairs(pages) do if page:IsVisible() then syncPage(page) end end
end)
ns:RegisterCallback("SYNC_CHANGED", function()
    for _, page in ipairs(pages) do if page:IsVisible() then syncPage(page) end end
end)
