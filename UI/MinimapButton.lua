local addonName, ns = ...
local button, dragging, angle

local function position()
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(angle) * ns.Constants.MinimapRadius,
        math.sin(angle) * ns.Constants.MinimapRadius)
end

local function dragUpdate()
    local cursorX, cursorY = GetCursorPosition()
    local centerX, centerY = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    if not cursorX or not cursorY or not centerX or not centerY or not scale or scale <= 0 then return end
    angle = math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)
    position()
end

local function stopDrag()
    if not dragging then return end
    dragging = false
    button:SetScript("OnUpdate", nil)
    ns:SetSetting("minimapAngle", angle)
end

local function apply()
    if not button then return end
    angle = ns.Database.GetSetting("minimapAngle")
    position()
    button:SetShown(not ns.Database.GetSetting("hideMinimapButton"))
end

local function create()
    if button then return end
    button = CreateFrame("Button", nil, Minimap)
    ns.UI.MinimapButton = button
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(ns.Constants.Icon)
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    -- The square addon artwork has no alpha channel; round it to fit inside the tracking border.
    if icon.SetMask then icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:SetScript("OnDragStart", function()
        dragging = true
        GameTooltip:Hide()
        button:SetScript("OnUpdate", dragUpdate)
    end)
    button:SetScript("OnDragStop", stopDrag)
    button:SetScript("OnHide", stopDrag)
    button:SetScript("OnClick", function(_, mouseButton)
        if dragging then return end
        if mouseButton == "RightButton" then
            ns:FireCallback("TOGGLE_OPTIONS")
        else
            ns.Commands.Route("toggle")
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(ns.L.TITLE, 1, 1, 1)
        GameTooltip:AddLine(ns.L.MINIMAP_LEFT, 1, 1, 1)
        GameTooltip:AddLine(ns.L.MINIMAP_RIGHT, 1, 1, 1)
        GameTooltip:AddLine(ns.L.MINIMAP_DRAG, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    apply()
end

ns:RegisterCallback("WORLD_READY", create)
ns:RegisterCallback("SETTINGS_CHANGED", function(key)
    if key == "minimapAngle" or key == "hideMinimapButton" then apply() end
end)
