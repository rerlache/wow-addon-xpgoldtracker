local addonName, ns = ...
local UI, U, L = ns.UI, ns.Utils, ns.L

local function create()
    local frame = UI.Panel("xp")
    for _, name in ipairs({ "levelText", "durationText", "remainingText", "etaText", "totalPlayed", "levelPlayed", "mobsText" }) do
        frame[name] = UI.Label(frame)
        frame.labels[#frame.labels + 1] = frame[name]
    end
    frame.levelText:SetJustifyH("CENTER")
    frame.remainingText:SetJustifyH("RIGHT")
    frame.levelPlayed:SetJustifyH("RIGHT")
    frame.etaText:SetJustifyH("CENTER")
    frame.mobsText:SetJustifyH("CENTER")
    frame.bar = CreateFrame("StatusBar", nil, frame)
    frame.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    frame.bar:SetStatusBarColor(0.25, 0.55, 1, 1)
    frame.bar:SetMinMaxValues(0, 1)
    frame.restedBar = CreateFrame("StatusBar", nil, frame)
    frame.restedBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    frame.restedBar:SetStatusBarColor(0.1, 0.9, 0.45, 1)
    frame.restedBar:SetMinMaxValues(0, 1)
    frame.restedBar:Hide()
    frame.restedText = UI.Label(frame.bar)
    frame.restedText:SetJustifyH("RIGHT")
    frame.restedText:SetTextColor(0.1, 1, 0.55)
    frame.labels[#frame.labels + 1] = frame.restedText
    local background = frame.bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.10, 0.12, 0.16, 0.9)
    frame.currentXPText = UI.Label(frame.bar)
    frame.currentXPText:SetJustifyH("LEFT")
    frame.labels[#frame.labels + 1] = frame.currentXPText
    frame.requiredXPText = UI.Label(frame.bar)
    frame.requiredXPText:SetJustifyH("RIGHT")
    frame.labels[#frame.labels + 1] = frame.requiredXPText
    frame:SetScript("OnMouseUp", function(self, mouseButton)
        if mouseButton ~= "RightButton" then return end
        if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then
            ns:WarnOnce("CONTEXT_MENU_UNAVAILABLE"); return
        end
        MenuUtil.CreateContextMenu(self, function(_, rootDescription)
            rootDescription:CreateTitle(L.SETTINGS_MENU)
            UI.AddLockMenuEntry(rootDescription, "xp")
            rootDescription:CreateButton(L.OPEN_SETTINGS, function() ns.Commands.Route("config") end)
        end)
    end)
    return frame
end

local function apply(frame)
    local size = ns.Database.GetSetting("xpFontSize")
    local row = size + 6
    local width = UI.ApplyPanel(frame, "xp", row * 4 + 24)
    local columnWidth = (width - 24) / 3
    frame.durationText:SetWidth(columnWidth)
    frame.levelText:SetWidth(columnWidth)
    frame.remainingText:SetWidth(columnWidth)
    frame.totalPlayed:SetWidth(columnWidth)
    frame.levelPlayed:SetWidth(columnWidth)
    frame.etaText:SetWidth(columnWidth)
    frame.mobsText:SetWidth(columnWidth)
    frame.durationText:SetPoint("TOPLEFT", 12, -8)
    frame.levelText:SetPoint("TOPLEFT", 12 + columnWidth, -8)
    frame.remainingText:SetPoint("TOPLEFT", 12 + columnWidth * 2, -8)
    frame.bar:SetPoint("TOPLEFT", 12, -12 - row)
    frame.bar:SetSize(width - 24, row)
    frame.restedText:ClearAllPoints()
    local barColumnWidth = (width - 24) / 3
    frame.restedText:SetPoint("CENTER", frame.bar, "CENTER")
    frame.restedText:SetJustifyH("CENTER")
    frame.restedText:SetWidth(barColumnWidth)
    frame.currentXPText:ClearAllPoints()
    frame.currentXPText:SetPoint("LEFT", frame.bar, "LEFT", 8, 0)
    frame.currentXPText:SetWidth(barColumnWidth)
    frame.requiredXPText:ClearAllPoints()
    frame.requiredXPText:SetPoint("RIGHT", frame.bar, "RIGHT", -8, 0)
    frame.requiredXPText:SetWidth(barColumnWidth)
    frame.totalPlayed:SetPoint("TOPLEFT", 12, -16 - row * 2)
    frame.etaText:SetPoint("TOPLEFT", 12 + columnWidth, -16 - row * 2)
    frame.levelPlayed:SetPoint("TOPLEFT", 12 + columnWidth * 2, -16 - row * 2)
    frame.mobsText:ClearAllPoints()
    frame.mobsText:SetPoint("TOPLEFT", 12 + columnWidth, -16 - row * 3)
end

local function updateLevel(frame, data)
    local rate = data.xpElapsed >= 5 and math.floor(data.sessionXP / data.xpElapsed * 3600)
    local level = data.level and L.XP_LEVEL:format(data.level) or L.UNAVAILABLE
    local label = frame.levelText
    label:SetText(L.XP_LEVEL_RATE:format(level, rate and U.FormatNumber(rate) or "-"))
    local path, _, flags = label:GetFont()
    local size = ns.Database.GetSetting("xpFontSize")
    label:SetFont(path, size, flags)
    local textWidth = label:GetUnboundedStringWidth()
    if textWidth > label:GetWidth() then
        label:SetFont(path, math.max(6, math.floor(size * label:GetWidth() / textWidth)), flags)
    end
end

local function render(frame, data)
    updateLevel(frame, data)
    if data.currentXP and data.requiredXP and data.requiredXP > 0 then
        frame.currentXPText:SetText(L.CURRENT_XP:format(U.FormatNumber(data.currentXP)))
        frame.requiredXPText:SetText(L.TOTAL_XP:format(U.FormatNumber(data.requiredXP)))
        frame.remainingText:SetText(L.REMAINING_XP:format(U.FormatNumber(math.max(0, data.requiredXP - data.currentXP))))
        frame.bar:SetValue(math.max(0, math.min(1, data.currentXP / data.requiredXP)))
        local restedBonus = U.NonNegative(data.restedBonusXP)
        if restedBonus and restedBonus > 0 then
            local currentFraction = math.max(0, math.min(1, data.currentXP / data.requiredXP))
            local restedFraction = math.min(restedBonus / data.requiredXP, 1 - currentFraction)
            if restedFraction > 0 then
                local barWidth = frame.bar:GetWidth()
                frame.restedBar:ClearAllPoints()
                frame.restedBar:SetPoint("TOPLEFT", frame.bar, "TOPLEFT", currentFraction * barWidth, 0)
                frame.restedBar:SetSize(restedFraction * barWidth, frame.bar:GetHeight())
                frame.restedBar:SetValue(1)
                frame.restedBar:Show()
            else
                frame.restedBar:Hide()
            end
            frame.restedText:SetText(L.RESTED_BONUS:format(U.FormatNumber(restedBonus)))
        else
            frame.restedBar:Hide()
            frame.restedText:SetText("")
        end
    else
        frame.bar:SetValue(0)
        frame.restedBar:Hide()
        frame.restedText:SetText("")
        frame.currentXPText:SetText(data.maxLevel and L.MAX_LEVEL or L.UNAVAILABLE)
        frame.requiredXPText:SetText("")
        frame.remainingText:SetText("")
    end
    local mobs = L.CALCULATING
    if data.maxLevel then
        mobs = L.MAX_LEVEL
    elseif not data.level or not data.currentXP or not data.requiredXP or data.requiredXP <= 0
        or not data.mobXPAvailable or not data.mobXPEnabled then
        mobs = L.UNAVAILABLE
    elseif data.mobXPCount > 0 and data.mobXPSum > 0 then
        local remaining = math.max(0, data.requiredXP - data.currentXP)
        mobs = L.MOBS_APPROX:format(U.FormatNumber(math.ceil(remaining * data.mobXPCount / data.mobXPSum)))
    end
    frame.mobsText:SetText(L.MOBS_TO_LEVEL:format(mobs))
end

local function clocks(frame, data)
    if not data.mobXPEnabled then render(frame, data) end
    local rate = data.xpElapsed > 0 and data.sessionXP * 3600 / data.xpElapsed or 0
    frame.durationText:SetText(L.SESSION_DURATION:format(U.Duration(data.elapsed)))
    frame.totalPlayed:SetText(L.TOTAL_PLAYED:format(data.totalPlayed and U.Duration(data.totalPlayed) or L.UNAVAILABLE))
    frame.levelPlayed:SetText(L.LEVEL_PLAYED:format(data.levelPlayed and U.Duration(data.levelPlayed) or L.UNAVAILABLE))
    updateLevel(frame, data)
    local eta = L.CALCULATING
    if data.maxLevel then
        eta = L.MAX_LEVEL
    elseif not data.currentXP or not data.requiredXP or data.requiredXP <= 0 then
        eta = L.UNAVAILABLE
    elseif data.xpIncomplete then
        eta = L.UNAVAILABLE
    elseif rate > 0 then
        eta = U.Duration(math.max(0, data.requiredXP - data.currentXP) / rate * 3600)
    end
    frame.etaText:SetText(L.ETA:format(eta))
end

UI:RegisterWindow("xp", create, apply, render, clocks)
