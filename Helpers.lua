local Addon = XPGoldGained

Addon.Formatting = Addon.Formatting or {}

function Addon.Formatting.Copper(copper)
    copper = math.max(0, tonumber(copper) or 0)

    local gold = math.floor(copper / 10000)
    copper = copper % 10000
    local silver = math.floor(copper / 100)
    local remainingCopper = copper % 100

    return gold, silver, remainingCopper
end

function Addon.Formatting.Currency(copper)
    local gold, silver, remainingCopper = Addon.Formatting.Copper(copper)
    return gold .. "g " .. silver .. "s " .. remainingCopper .. "c"
end

function Addon.Formatting.Number(number)
    number = math.max(0, tonumber(number) or 0)

    local digits = tostring(math.floor(number))
    local formatted = digits

    while #formatted > 3 do
        local remainder = #formatted % 3
        if remainder == 0 then
            remainder = 3
        end
        formatted = digits:sub(1, remainder)
        for position = remainder + 1, #digits, 3 do
            formatted = formatted .. "," .. digits:sub(position, position + 2)
        end
        break
    end

    return formatted
end

function Addon.Formatting.XPPerHour(xp, elapsedSeconds)
    elapsedSeconds = tonumber(elapsedSeconds) or 0
    if elapsedSeconds <= 0 then
        return "0"
    end

    local xpPerHour = math.floor((xp / elapsedSeconds) * 3600)
    return Addon.Formatting.Number(xpPerHour)
end

function Addon.Formatting.Duration(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)

    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local remainingSeconds = seconds % 60

    return string.format("%02d:%02d:%02d", hours, minutes, remainingSeconds)
end

function Addon.Formatting.PlayedDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))

    local days = math.floor(seconds / 86400)
    seconds = seconds % 86400
    local hours = math.floor(seconds / 3600)
    seconds = seconds % 3600
    local minutes = math.floor(seconds / 60)
    local remainingSeconds = seconds % 60

    if days > 0 then
        return string.format("%dd %02dh %02dm %02ds", days, hours, minutes, remainingSeconds)
    end

    return string.format("%02dh %02dm %02ds", hours, minutes, remainingSeconds)
end

function Addon.Formatting.EstimatedDuration(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)

    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)

    if days > 0 then
        return string.format("%dd %02dh %02dm", days, hours, minutes)
    end

    return string.format("%02dh %02dm", hours, minutes)
end

Addon.UI = Addon.UI or {}

function Addon.UI.CreateFontString(parent, relativeTo, offsetY)
    local fontString = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fontString:SetPoint("TOPLEFT", relativeTo, "BOTTOMLEFT", 0, offsetY or -10)
    return fontString
end

function Addon.UI.CreateCheckbox(parent, index, setting)
    local checkbox = CreateFrame(
        "CheckButton",
        "XPGCheckboxID" .. index,
        parent,
        "UICheckButtonTemplate"
    )

    checkbox.Text:SetText(setting.settingText)
    checkbox:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -30 + (index * -30))
    checkbox:SetChecked(Addon.Database.GetSetting(setting.settingsKey))

    checkbox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(setting.settingTooltip, nil, nil, nil, nil, true)
    end)
    checkbox:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    checkbox:SetScript("OnClick", function(self)
        local enabled = self:GetChecked()
        Addon.Database.SetSetting(setting.settingsKey, enabled)

        if setting.settingsKey == "showXPFrame" then
            if enabled then
                if XPGoldGainedXPFrame then
                    XPGoldGainedXPFrame:Show()
                end
            elseif XPGoldGainedXPFrame then
                XPGoldGainedXPFrame:Hide()
            end
        elseif setting.settingsKey == "showGoldFrame" then
            if enabled then
                if XPGoldGainedGoldFrame then
                    XPGoldGainedGoldFrame:Show()
                end
            elseif XPGoldGainedGoldFrame then
                XPGoldGainedGoldFrame:Hide()
            end
        end
    end)

    return checkbox
end

function Addon.UI.SaveFramePosition(frameName, frame)
    if not frame or not frame.GetPoint then
        return
    end

    local point, relativeTo, relativePoint, offsetX, offsetY = frame:GetPoint()
    if not point then
        return
    end

    local relativeToName
    if relativeTo and relativeTo.GetName then
        relativeToName = relativeTo:GetName()
    end

    XPGoldDB.framePositions = XPGoldDB.framePositions or {}
    XPGoldDB.framePositions[frameName] = {
        point = point,
        relativeTo = relativeToName or "UIParent",
        relativePoint = relativePoint,
        offsetX = offsetX or 0,
        offsetY = offsetY or 0,
    }
end

function Addon.UI.RestoreFramePosition(frameName, frame)
    XPGoldDB.framePositions = XPGoldDB.framePositions or {}
    local position = XPGoldDB.framePositions[frameName]
    if not position or type(position) ~= "table" then
        return false
    end

    local relativeTo = _G[position.relativeTo]
    if type(relativeTo) ~= "table" then
        relativeTo = UIParent
    end

    frame:ClearAllPoints()
    frame:SetPoint(
        position.point,
        relativeTo,
        position.relativePoint,
        position.offsetX or 0,
        position.offsetY or 0
    )
    return true
end

function Addon.UI.ApplyFontSize(frame, fontSize)
    if not frame or not frame.GetRegions then
        return
    end

    fontSize = tonumber(fontSize) or 12

    for _, region in ipairs({ frame:GetRegions() }) do
        if region.GetFont then
            local fontPath, _, fontFlags = region:GetFont()
            if fontPath then
                region:SetFont(fontPath, fontSize, fontFlags)
            end
        end
    end
end

function Addon.UI.CreateSlider(parent, label, key, minimum, maximum, step, yOffset, onChanged)
    local slider = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    slider:SetSize(180, 16)
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", 200, yOffset)
    slider:SetMinMaxValues(minimum, maximum)
    slider:SetValueStep(step)

    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end

    local value = tonumber(Addon.Database.GetSetting(key)) or minimum
    slider:SetValue(value)

    slider.Label = slider:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    slider.Label:SetPoint("RIGHT", slider, "LEFT", -10, 0)
    slider.Label:SetText(label)

    if slider.Low then
        slider.Low:SetText(tostring(minimum))
    end
    if slider.High then
        slider.High:SetText(tostring(maximum))
    end

    slider.EditBox = CreateFrame("EditBox", nil, slider, "InputBoxTemplate")
    slider.EditBox:SetSize(55, 20)
    slider.EditBox:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    slider.EditBox:SetAutoFocus(false)
    slider.EditBox:SetNumeric(true)

    local updating = false

    local function updateValue(newValue)
        newValue = math.floor(tonumber(newValue) or minimum)
        newValue = math.max(minimum, math.min(maximum, newValue))

        updating = true
        slider:SetValue(newValue)
        slider.EditBox:SetText(tostring(newValue))
        updating = false

        Addon.Database.SetSetting(key, newValue)
        if onChanged then
            onChanged(newValue)
        end
    end

    slider.EditBox:SetScript("OnEnterPressed", function(self)
        updateValue(self:GetText())
        self:ClearFocus()
    end)
    slider.EditBox:SetScript("OnEditFocusLost", function(self)
        updateValue(self:GetText())
    end)

    updateValue(value)
    slider:SetScript("OnValueChanged", function(_, newValue)
        if not updating then
            updateValue(newValue)
        end
    end)

    return slider
end

function Addon.UI.CreateFontSizeDropdown(parent, label, key, yOffset, onChanged)
    local dropdown = CreateFrame("Frame", nil, parent, "UIDropDownMenuTemplate")
    dropdown:SetPoint("TOPLEFT", parent, "TOPLEFT", 200, yOffset)

    dropdown.Label = dropdown:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dropdown.Label:SetPoint("RIGHT", dropdown, "LEFT", -10, 0)
    dropdown.Label:SetText(label)

    local fontSizes = { 8, 10, 11, 12, 14, 16, 18, 20 }

    UIDropDownMenu_Initialize(dropdown, function()
        for _, fontSize in ipairs(fontSizes) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = tostring(fontSize) .. " px"
            info.value = fontSize
            info.checked = tonumber(Addon.Database.GetSetting(key)) == fontSize
            info.func = function()
                Addon.Database.SetSetting(key, fontSize)
                UIDropDownMenu_SetText(dropdown, tostring(fontSize) .. " px")
                if onChanged then
                    onChanged(fontSize)
                end
            end
            UIDropDownMenu_AddButton(info)
        end
    end)

    local current = tonumber(Addon.Database.GetSetting(key)) or 12
    UIDropDownMenu_SetWidth(dropdown, 100)
    UIDropDownMenu_SetText(dropdown, tostring(current) .. " px")

    return dropdown
end
