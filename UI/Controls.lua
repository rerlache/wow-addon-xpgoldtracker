local Addon = XPGoldGained
Addon.UI = Addon.UI or {}

function Addon.UI.CreateFontString(parent, relativeTo, offsetY)
    local fontString = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fontString:SetPoint("TOPLEFT", relativeTo, "BOTTOMLEFT", 0, offsetY or -10)
    return fontString
end

function Addon.UI.CreateCheckbox(parent, index, setting)
    local checkbox = CreateFrame("CheckButton", "XPGCheckboxID" .. index, parent)
    checkbox:SetSize(16, 16)

    checkbox.border = checkbox:CreateTexture(nil, "BACKGROUND")
    checkbox.border:SetAllPoints()
    checkbox.border:SetColorTexture(0.65, 0.65, 0.65, 1)

    checkbox.checkedTexture = checkbox:CreateTexture(nil, "ARTWORK")
    checkbox.checkedTexture:SetPoint("TOPLEFT", 3, -3)
    checkbox.checkedTexture:SetPoint("BOTTOMRIGHT", -3, 3)
    checkbox.checkedTexture:SetColorTexture(0.25, 0.75, 1.0, 1)

    checkbox.Text = checkbox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    checkbox.Text:SetPoint("LEFT", checkbox, "RIGHT", 6, 0)
    checkbox.Text:SetText(setting.settingText)
    checkbox:SetPoint("TOPLEFT", parent, "TOPLEFT", 15, -35 - (index * 30))

    local enabled = Addon.Database.GetSetting(setting.settingsKey)
    checkbox:SetChecked(enabled)
    checkbox.checkedTexture:SetShown(enabled)

    checkbox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(setting.settingTooltip, nil, nil, nil, nil, true)
    end)
    checkbox:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    checkbox:SetScript("OnClick", function(self)
        local checked = self:GetChecked()
        self.checkedTexture:SetShown(checked)
        Addon.Database.SetSetting(setting.settingsKey, checked)

        if setting.settingsKey == "showXPFrame" then
            Addon.UI.ApplyFrameVisibility(Addon.UI.XPFrame, "showXPFrame")
        elseif setting.settingsKey == "showGoldFrame" then
            Addon.UI.ApplyFrameVisibility(Addon.UI.GoldFrame, "showGoldFrame")
        end
    end)

    return checkbox
end

function Addon.UI.CreateSlider(parent, label, key, minimum, maximum, step, yOffset, onChanged)
    local slider = CreateFrame("Slider", nil, parent)
    slider:SetSize(180, 16)
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", 200, yOffset)
    slider:SetMinMaxValues(minimum, maximum)
    slider:SetValueStep(step)

    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end

    slider.Label = slider:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    slider.Label:SetPoint("RIGHT", slider, "LEFT", -10, 0)
    slider.Label:SetText(label)

    if slider.Low then slider.Low:SetText(tostring(minimum)) end
    if slider.High then slider.High:SetText(tostring(maximum)) end

    slider.EditBox = CreateFrame("EditBox", nil, slider)
    slider.EditBox:SetSize(55, 20)
    slider.EditBox:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    slider.EditBox:SetAutoFocus(false)
    slider.EditBox:SetNumeric(true)
    slider.EditBox:SetFontObject("GameFontHighlight")

    slider.EditBox.background = slider.EditBox:CreateTexture(nil, "BACKGROUND")
    slider.EditBox.background:SetAllPoints()
    slider.EditBox.background:SetColorTexture(0.12, 0.12, 0.12, 1)

    slider.track = slider:CreateTexture(nil, "BACKGROUND")
    slider.track:SetPoint("LEFT", 0, 0)
    slider.track:SetPoint("RIGHT", 0, 0)
    slider.track:SetHeight(6)
    slider.track:SetColorTexture(0.35, 0.35, 0.35, 1)

    slider.fill = slider:CreateTexture(nil, "ARTWORK")
    slider.fill:SetPoint("LEFT", slider.track, "LEFT", 0, 0)
    slider.fill:SetHeight(6)
    slider.fill:SetColorTexture(0.25, 0.75, 1.0, 1)

    slider.thumb = slider:CreateTexture(nil, "OVERLAY")
    slider.thumb:SetSize(14, 14)
    slider.thumb:SetColorTexture(0.85, 0.85, 0.85, 1)

    local updating = false

    local function updateVisual(newValue)
        local width = slider:GetWidth()
        local ratio = maximum > minimum
            and math.max(0, math.min(1, (newValue - minimum) / (maximum - minimum)))
            or 0
        slider.fill:SetWidth(math.max(0, width * ratio))
        slider.thumb:ClearAllPoints()
        slider.thumb:SetPoint("CENTER", slider, "LEFT", width * ratio, 0)
    end

    local function updateValue(newValue)
        newValue = math.floor(tonumber(newValue) or minimum)
        newValue = math.max(minimum, math.min(maximum, newValue))

        updating = true
        slider:SetValue(newValue)
        slider.EditBox:SetText(tostring(newValue))
        updateVisual(newValue)
        updating = false

        Addon.Database.SetSetting(key, newValue)
        if onChanged then onChanged(newValue) end
    end

    slider.EditBox:SetScript("OnEnterPressed", function(self)
        updateValue(self:GetText())
        self:ClearFocus()
    end)
    slider.EditBox:SetScript("OnEditFocusLost", function(self)
        updateValue(self:GetText())
    end)

    slider:SetScript("OnValueChanged", function(_, newValue)
        newValue = math.floor(tonumber(newValue) or minimum)
        updateVisual(newValue)
        if not updating then updateValue(newValue) end
    end)

    slider:EnableMouse(true)
    slider:SetScript("OnMouseDown", function(self)
        self:SetScript("OnUpdate", function(sliderFrame)
            local cursorX = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            local left = sliderFrame:GetLeft()
            local width = sliderFrame:GetWidth()
            if cursorX and scale and left and width and width > 0 then
                local ratio = math.max(0, math.min(1, ((cursorX / scale) - left) / width))
                local newValue = minimum + (ratio * (maximum - minimum))
                newValue = math.floor((newValue / step) + 0.5) * step
                updateValue(newValue)
            end
        end)
    end)
    slider:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    updateValue(tonumber(Addon.Database.GetSetting(key)) or minimum)
    return slider
end

function Addon.UI.CreateFontSizeDropdown(parent, label, key, yOffset, onChanged)
    local fontSizes = { 8, 10, 11, 12, 14, 16, 18, 20 }
    local dropdown = CreateFrame("Button", nil, parent)
    dropdown:SetSize(100, 24)
    dropdown:SetPoint("TOPLEFT", parent, "TOPLEFT", 200, yOffset)

    dropdown.background = dropdown:CreateTexture(nil, "BACKGROUND")
    dropdown.background:SetAllPoints()
    dropdown.background:SetColorTexture(0.18, 0.18, 0.20, 1)

    dropdown.text = dropdown:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    dropdown.text:SetPoint("CENTER")

    dropdown.Label = dropdown:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dropdown.Label:SetPoint("RIGHT", dropdown, "LEFT", -10, 0)
    dropdown.Label:SetText(label)

    local current = tonumber(Addon.Database.GetSetting(key)) or 12

    local function updateText()
        dropdown.text:SetText(tostring(current) .. " px")
    end

    updateText()

    dropdown:SetScript("OnClick", function()
        local index = 1
        for i, value in ipairs(fontSizes) do
            if value == current then
                index = i
                break
            end
        end

        index = (index % #fontSizes) + 1
        current = fontSizes[index]
        Addon.Database.SetSetting(key, current)
        updateText()
        if onChanged then onChanged(current) end
    end)

    return dropdown
end
