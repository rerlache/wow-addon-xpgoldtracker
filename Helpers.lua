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
        local enabled = self:GetChecked()
        self.checkedTexture:SetShown(enabled)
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
    local slider = CreateFrame("Slider", nil, parent)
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

    slider.EditBox = CreateFrame("EditBox", nil, slider)
    slider.EditBox:SetSize(55, 20)
    slider.EditBox:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    slider.EditBox:SetAutoFocus(false)
    slider.EditBox:SetNumeric(true)
    slider.EditBox:SetFontObject("GameFontHighlight")

    slider.EditBox.background = slider.EditBox:CreateTexture(nil, "BACKGROUND")
    slider.EditBox.background:SetAllPoints()
    slider.EditBox.background:SetColorTexture(0.12, 0.12, 0.12, 1)

    local updating = false

    local function updateValue(newValue)
        newValue = math.floor(tonumber(newValue) or minimum)
        newValue = math.max(minimum, math.min(maximum, newValue))

        updating = true
        slider:SetValue(newValue)
        slider.EditBox:SetText(tostring(newValue))
        updateVisual(newValue)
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

    local function updateVisual(newValue)
        local width = slider:GetWidth()
        local ratio = maximum > minimum
            and math.max(0, math.min(1, (newValue - minimum) / (maximum - minimum)))
            or 0

        slider.fill:SetWidth(math.max(0, width * ratio))
        slider.thumb:ClearAllPoints()
        slider.thumb:SetPoint("CENTER", slider, "LEFT", width * ratio, 0)
    end

    updateVisual(value)

    slider:SetScript("OnValueChanged", function(_, newValue)
        newValue = math.floor(tonumber(newValue) or minimum)
        updateVisual(newValue)
        if not updating then
            updateValue(newValue)
        end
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

    return slider
end

function Addon.UI.CreateStyleDropdown(parent, yOffset, onChanged)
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
    dropdown.Label:SetText("Frame Style")

    local current = XPGoldDB.settings.frameStyle or "Modern"
    if current ~= "Classic" then
        current = "Modern"
    end
    dropdown.text:SetText(current)

    dropdown:SetScript("OnClick", function()
        current = current == "Modern" and "Classic" or "Modern"
        Addon.Database.SetSetting("frameStyle", current)
        dropdown.text:SetText(current)
        if onChanged then
            onChanged(current)
        end
    end)

    return dropdown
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

        if onChanged then
            onChanged(current)
        end
    end)

    return dropdown
end

function Addon.UI.CreatePanel(frameName, width, height, titleText, showTitleBar)
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetSize(width, height)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)

    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetAllPoints()
    frame.background:SetColorTexture(0.08, 0.08, 0.10, 0.96)

    frame.showTitleBar = showTitleBar ~= false

    frame.borderTop = frame:CreateTexture(nil, "BORDER")
    frame.borderTop:SetPoint("TOPLEFT", 0, 0)
    frame.borderTop:SetPoint("TOPRIGHT", 0, 0)
    frame.borderTop:SetHeight(30)
    frame.borderTop:SetColorTexture(0.16, 0.16, 0.20, 1)

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -8)
    frame.title:SetText(titleText or "")

    frame.closeButton = CreateFrame("Button", nil, frame)
    frame.closeButton:SetSize(22, 22)
    frame.closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)

    frame.closeButton.background = frame.closeButton:CreateTexture(nil, "BACKGROUND")
    frame.closeButton.background:SetAllPoints()
    frame.closeButton.background:SetColorTexture(0.24, 0.24, 0.28, 1)

    frame.closeButton.text = frame.closeButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.closeButton.text:SetPoint("CENTER")
    frame.closeButton.text:SetText("X")

    frame.closeButton:SetScript("OnClick", function()
        frame:Hide()
    end)

    if not frame.showTitleBar then
        frame.borderTop:Hide()
        frame.title:Hide()
        frame.closeButton:Hide()
    end

    function frame:SetBackgroundAlpha(alpha)
        alpha = math.max(0, math.min(1, tonumber(alpha) or 0.6))
        frame.background:SetAlpha(alpha)
    end

    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
    end)

    frame.borders = {}
    for edgeName, pointTable in pairs({
        top = { "TOPLEFT", "TOPRIGHT", 0, -2, 2 },
        bottom = { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 2, 2 },
        left = { "TOPLEFT", "BOTTOMLEFT", -2, 0, 2 },
        right = { "TOPRIGHT", "BOTTOMRIGHT", 2, 0, 2 },
    }) do
        local texture = frame:CreateTexture(nil, "OVERLAY")
        if edgeName == "top" or edgeName == "bottom" then
            texture:SetPoint(pointTable[1], 0, pointTable[4])
            texture:SetPoint(pointTable[2], 0, pointTable[4])
            texture:SetHeight(pointTable[5])
        else
            texture:SetPoint(pointTable[1], pointTable[3], 0)
            texture:SetPoint(pointTable[2], pointTable[3], 0)
            texture:SetWidth(pointTable[5])
        end
        texture:SetColorTexture(0.52, 0.43, 0.25, 1)
        texture:Hide()
        frame.borders[edgeName] = texture
    end

    frame.currentFrameStyle = "Modern"

    function frame:ApplyFrameStyle(style)
        style = style == "Classic" and "Classic" or "Modern"
        frame.currentFrameStyle = style

        if style == "Classic" then
            frame.background:SetColorTexture(0.10, 0.09, 0.07, 0.96)
            if frame.showTitleBar then
                frame.borderTop:SetColorTexture(0.38, 0.31, 0.18, 1)
                frame.title:SetTextColor(1.0, 0.82, 0.55, 1)
            end
            for _, border in pairs(frame.borders) do
                border:Show()
            end
        else
            frame.background:SetColorTexture(0.08, 0.08, 0.10, 0.96)
            if frame.showTitleBar then
                frame.borderTop:SetColorTexture(0.16, 0.16, 0.20, 1)
                frame.title:SetTextColor(1.0, 1.0, 1.0, 1)
            end
            for _, border in pairs(frame.borders) do
                border:Hide()
            end
        end
    end

    return frame
end
