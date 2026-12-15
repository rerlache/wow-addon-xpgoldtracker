local addonName, ns = ...
local UI = ns.UI
local category, pending = nil, false
local pages = {}
local checkboxes = {
    { "enableGoldTracking", "TRACK_GOLD" }, { "enableXPTracking", "TRACK_XP" },
    { "showXPFrame",        "SHOW_XP" }, { "showGoldFrame", "SHOW_GOLD" },
    { "enableDebugLogging", "DEBUG" }, { "hideMinimapButton", "HIDE_MINIMAP" },
}
local sliders = {
    { "FrameWidth", "WIDTH" }, { "FrameHeight", "HEIGHT" },
    { "FontSize",   "FONT_SIZE" }, { "FrameTransparency", "TRANSPARENCY" },
}

local function checkbox(parent, key, labelKey, y)
    local control = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    control:SetSize(26, 26)
    control:SetPoint("TOPLEFT", 20, y)
    local label = UI.Label(control, ns.L[labelKey])
    label:SetPoint("LEFT", control, "RIGHT", 4, 0)
    label:SetWidth(480)
    control:SetScript("OnClick", function(self) ns:SetSetting(key, not not self:GetChecked()) end)
    control.sync = function() control:SetChecked(ns.Database.GetSetting(key)) end
    return control
end

local function slider(parent, key, labelKey, y)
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
        for index, entry in ipairs(checkboxes) do
            page.controls[#page.controls + 1] = checkbox(page, entry[1], entry[2], -55 - (index - 1) * 34)
        end
        local hint = UI.Label(page, ns.L.SESSION_HINT)
        hint:SetPoint("TOPLEFT", 24, -285)
        hint:SetWidth(500); hint:SetWordWrap(true)
        local reset = UI.Button(page, ns.L.RESET_GOLD, 200, function() ns:ResetGoldSession() end)
        reset:SetPoint("TOPLEFT", 24, -350)
    else
        for index, entry in ipairs(sliders) do
            page.controls[#page.controls + 1] = slider(page, page.kind .. entry[1], entry[2], -65 - (index - 1) * 78)
        end
        local hint = UI.Label(page, ns.L.TRANSPARENCY_HINT)
        hint:SetPoint("TOPLEFT", 24, -370)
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
