local addonName, ns = ...
local UI = ns.UI
local category, pending = nil, false
local pages = {}
local moduleCheckboxes = {
    { "enableXPTracking", "TRACK_XP" }, { "enableGoldTracking", "TRACK_GOLD" },
}
local generalCheckboxes = { { "enableDebugLogging", "DEBUG" }, { "hideMinimapButton", "HIDE_MINIMAP" } }
local sliders = {
    { "FrameWidth", "WIDTH" }, { "FrameHeight", "HEIGHT" },
    { "FontSize",   "FONT_SIZE" }, { "FrameTransparency", "TRANSPARENCY" },
}

local function checkbox(parent, key, labelKey, y, addon)
    local control = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    control:SetSize(26, 26)
    control:SetPoint("TOPLEFT", 20, y)
    local label = UI.Label(control, ns.L[labelKey])
    label:SetPoint("LEFT", control, "RIGHT", 4, 0)
    label:SetWidth(480)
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

local function tsmSourceDropdown(parent)
    local control = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    control:SetSize(300, 24)
    control:SetPoint("TOPLEFT", 24, -216)
    control:Hide()
    local label = UI.Label(control, ns.L.TSM_PRICE_SOURCE)
    label:SetPoint("BOTTOMLEFT", control, "TOPLEFT", 0, 2)
    local function isSelected(source) return ns.Database.GetSetting("tsmPriceSource") == source end
    local function selectSource(source) ns:SetSetting("tsmPriceSource", source) end
    control:SetupMenu(function(_, root)
        for _, source in ipairs(ns.Constants.TSMPriceSources) do
            root:CreateRadio(source, isSelected, selectSource, source)
        end
    end)
    control.sync = function()
        local visible = ns.Database.GetSetting("useTSM") and ns.API.IsAddonInstalled("TradeSkillMaster")
        control:SetShown(visible)
        if visible then control:OverrideText(ns.Database.GetSetting("tsmPriceSource")) end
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
    else
        local enabledKey = page.kind == "xp" and "enableXPTracking" or "enableGoldTracking"
        local showKey = page.kind == "xp" and "showXPFrame" or "showGoldFrame"
        local trackLabel = page.kind == "xp" and "TRACK_XP" or "TRACK_GOLD"
        local showLabel = page.kind == "xp" and "SHOW_XP" or "SHOW_GOLD"
        page.controls[#page.controls + 1] = checkbox(page, enabledKey, trackLabel, -55)
        page.controls[#page.controls + 1] = checkbox(page, showKey, showLabel, -89)
        local offset, step, hintY = 0, 78, -440
        if page.kind == "gold" then
            page.controls[#page.controls + 1] = checkbox(page, "useAuctionator", "USE_AUCTIONATOR", -123, "Auctionator")
            page.controls[#page.controls + 1] = checkbox(page, "useTSM", "USE_TSM", -157, "TradeSkillMaster")
            page.controls[#page.controls + 1] = tsmSourceDropdown(page)
            offset, step, hintY = 115, 62, -503
        end
        for index, entry in ipairs(sliders) do
            page.controls[#page.controls + 1] = slider(page, page.kind .. entry[1], entry[2], -135 - offset - (index - 1) * step, enabledKey)
        end
        local hint = UI.Label(page, ns.L.TRANSPARENCY_HINT)
        hint:SetPoint("TOPLEFT", 24, hintY)
        hint:SetWidth(500); hint:SetWordWrap(true)
    end
    syncPage(page)
end

local function makePage(kind, titleKey)
    local page = CreateFrame("Frame") -- Lightweight shell; controls are lazy.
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

function UI:ToggleOptions()
    if SettingsPanel and SettingsPanel:IsShown() then
        if type(HideUIPanel) == "function" then
            HideUIPanel(SettingsPanel)
        else
            SettingsPanel:Hide()
        end
        return
    end
    self:OpenOptions()
end

ns:RegisterCallback("DATABASE_READY", register)
ns:RegisterCallback("SAFE_UI_READY", function() if pending then register() end end)
ns:RegisterCallback("OPEN_OPTIONS", function() UI:OpenOptions() end)
ns:RegisterCallback("TOGGLE_OPTIONS", function() UI:ToggleOptions() end)
ns:RegisterCallback("SETTINGS_CHANGED", function()
    for _, page in ipairs(pages) do if page:IsShown() then syncPage(page) end end
end)
