local checkboxes = 0
local settings = {
    {
        settingText = "Enable tracking of Kills",
        settingsKey = "enableKillTracking",
        settingTooltip = "While enabled, your kills will be tracked."
    },
    {
        settingText = "Enable tracking of Gold",
        settingsKey = "enableGoldTracking",
        settingTooltip = "While enabled, your earned money by kills will be tracked."
    }
}


local settingsFrame = CreateFrame("Frame", "XPGoldGainedSettingsFrame", UIParent, "BasicFrameTemplateWithInset")
settingsFrame:SetSize(400, 300)
settingsFrame:SetPoint("CENTER")
settingsFrame.TitleBg:SetHeight(30)
settingsFrame.title = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
settingsFrame.title:SetPoint("CENTER", settingsFrame.TitleBg, "CENTER", 0, 7)
settingsFrame.title:SetText("XP and Gold Gained Settings")
settingsFrame:Hide()
settingsFrame:EnableMouse(true)
settingsFrame:SetMovable(true)
settingsFrame:RegisterForDrag("LeftButton")

settingsFrame:SetScript("OnDragStart", function (self)
    self:StartMoving()
end)
settingsFrame:SetScript("OnDragStop", function (self)
    self:StopMovingOrSizing()
end)

SLASH_XGGSETTINGS1 = "/xgo"
SLASH_XGGSETTINGS2 = "/xggs"
SlashCmdList["XGGSETTINGS"] = function ()
    if settingsFrame:IsShown() then
        settingsFrame:Hide()
    else
        settingsFrame:Show()
    end
end

local function CreateCheckbox(checkboxText, key, checkboxTooltip)
    local checkbox = CreateFrame("CheckButton", "XPGCheckboxID" .. checkboxes, settingsFrame, "UICheckButtonTemplate")
    checkbox.Text:SetText(checkboxText)
    checkbox:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 10, -30 + (checkboxes * -30))

    if XPGoldDB.settingsKeys[key] == nil then
        XPGoldDB.settingsKeys[key] = true
    end

    checkbox:SetChecked(XPGoldDB.settingsKeys[key])

    checkbox:SetScript("OnEnter", function (self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(checkboxTooltip, nil, nil, nil, nil, true)
    end)
    checkbox:SetScript("OnLeave", function (self)
        GameTooltip:Hide()
    end)
    checkbox:SetScript("OnClick", function (self)
        XPGoldDB.settingsKeys[key] = self:GetChecked()
    end)

    checkboxes = checkboxes + 1

    return checkbox
end

local eventListenerFrame = CreateFrame("Frame", "XPGSettingsEventListener", UIParent)
eventListenerFrame:RegisterEvent("PLAYER_LOGIN")
eventListenerFrame:SetScript("OnEvent", function (self, event)
    if event == "PLAYER_LOGIN" then
        if not XPGoldDB.settingsKeys then
            XPGoldDB.settingsKeys = {}
        end
        for _, setting in pairs(settings) do
            CreateCheckbox(setting.settingText, setting.settingsKey, setting.settingTooltip)
        end
    end 
end)