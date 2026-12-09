local Addon = XPGoldGained

Addon.UI = Addon.UI or {}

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

    Addon.Database.SetFramePosition(frameName, {
        point = point,
        relativeTo = relativeToName or "UIParent",
        relativePoint = relativePoint,
        offsetX = offsetX or 0,
        offsetY = offsetY or 0,
    })
end

function Addon.UI.RestoreFramePosition(frameName, frame)
    local position = Addon.Database.GetFramePosition(frameName)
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

function Addon.UI.CreatePanel(frameName, width, height, titleText, showTitleBar)
    local frame = Addon.UI.CreateClassicBox(frameName, width, height)

    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)

    frame.background = frame:CreateTexture(nil, "BACKGROUND")
    frame.background:SetAllPoints()
    frame.background:SetColorTexture(0.08, 0.08, 0.10, 0)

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
        if frame.SetBackdropColor then
            pcall(frame.SetBackdropColor, frame, 0.08, 0.08, 0.10, alpha)
        end
        if frame.SetBackdropBorderColor then
            pcall(frame.SetBackdropBorderColor, frame, 0.16, 0.16, 0.20, alpha)
        end
    end

    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
    end)

    return frame
end

function Addon.UI.CreateClassicBox(frameName, width, height)
    local ok, frame = pcall(CreateFrame, "Frame", frameName, UIParent, "BackdropTemplate")
    if not ok or not frame then
        frame = CreateFrame("Frame", frameName, UIParent)
    end

    frame:SetSize(width, height)
    frame:SetPoint("CENTER")

    if frame.SetBackdrop then
        pcall(frame.SetBackdrop, frame, {
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true,
            tileSize = 32,
            edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end

    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)

    return frame
end

function Addon.UI.ConfigureMovableFrame(frameName, frame, fallbackName)
    if not frame or not frame.SetMovable then
        return
    end

    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")

    if not Addon.UI.RestoreFramePosition(frameName, frame) and fallbackName then
        Addon.UI.RestoreFramePosition(fallbackName, frame)
    end

    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)

    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        Addon.UI.SaveFramePosition(frameName, self)
    end)
end

function Addon.UI.ApplyFrameVisibility(frame, settingKey)
    if not frame or not settingKey then
        return
    end

    if Addon.Database.GetSetting(settingKey) then
        frame:Show()
    else
        frame:Hide()
    end
end

function Addon.UI.ConfigurePersistentVisibility(frame, settingKey)
    if not frame or not settingKey then
        return
    end

    frame:HookScript("OnShow", function()
        Addon.Database.SetSetting(settingKey, true)
    end)

    frame:HookScript("OnHide", function()
        Addon.Database.SetSetting(settingKey, false)
    end)

    Addon.UI.ApplyFrameVisibility(frame, settingKey)
end
