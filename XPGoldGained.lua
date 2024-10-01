if not XPGoldDB then
    XPGoldDB = {}
end
print("XP and Gold Gained addon successfully loaded")

local mainFrame = CreateFrame("Frame", "XPGoldGained", UIParent, "BasicFrameTemplateWithInset")
mainFrame:SetSize(500, 350)
mainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
table.insert(UISpecialFrames, "XPGoldGained")

mainFrame.TitleBg:SetHeight(30)
mainFrame.title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
mainFrame.title:SetPoint("TOPLEFT", mainFrame.TitleBg, "TOPLEFT", 5, -3)
mainFrame.title:SetText("XP and Gold Gained")

mainFrame:EnableMouse(true)
mainFrame:SetMovable(true)
mainFrame:RegisterForDrag("LeftButton")

mainFrame.playerName = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
mainFrame.playerName:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 15, -35)
mainFrame.playerName:SetText("Character: " .. UnitName("player") .. " (Level " .. UnitLevel("player") .. ")")
mainFrame.totalPlayerKills = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
mainFrame.totalPlayerKills:SetPoint("TOPLEFT", mainFrame.playerName, "BOTTOMLEFT", 0, -10)
mainFrame.totalPlayerKills:SetText("Total Session Kills: ".. (XPGoldDB.kills or "0"))
mainFrame.totalCurrency = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
mainFrame.totalCurrency:SetPoint("TOPLEFT", mainFrame.totalPlayerKills, "BOTTOMLEFT", 0, -10)
mainFrame.totalCurrency:SetText("Gold: " .. (XPGoldDB.gold or "0") .. " Silver: " .. (XPGoldDB.silver or "0") .. " Copper: " .. (XPGoldDB.copper or "0"))

mainFrame:SetScript("OnDragStart", function (self)  
    self:StartMoving()    
end)
mainFrame:SetScript("OnDragStop", function (self)
    self:StopMovingOrSizing()
end)
mainFrame:SetScript("OnShow", function ()
    PlaySound(808)
    mainFrame.totalPlayerKills:SetText("Total Session Kills: ".. (XPGoldDB.kills or "0"))
    mainFrame.totalCurrency:SetText("Gold: " .. (XPGoldDB.gold or "0") .. " Silver: " .. (XPGoldDB.silver or "0") .. " Copper: " .. (XPGoldDB.copper or "0"))
end)
mainFrame:SetScript("OnHide", function ()
    PlaySound(808)
end)


SLASH_XPANDGOLDGAIN1 = "/xpgold"
SLASH_XPANDGOLDGAIN2 = "/xgg"
SlashCmdList["XPANDGOLDGAIN"] = function (msg)
    print(msg or "no input")
    if mainFrame:IsShown() then
        mainFrame:Hide()
    else
        mainFrame:Show()
    end
end

local eventListenerFrame = CreateFrame("Frame", "XGGEventListenerFrame", UIParent)
local function eventHandler(self, event, ...)
    -- print("-- debugging --")
    local _, eventType = CombatLogGetCurrentEventInfo()
    if event == "COMBAT_LOG_EVENT_UNFILTERED" and XPGoldDB.settingsKeys.enableKillTracking then
        if eventType and eventType == "PARTY_KILL" then
            if not XPGoldDB.kills then
                XPGoldDB.kills = 1
            else
                XPGoldDB.kills = XPGoldDB.kills + 1
            end
        end
    elseif event == "CHAT_MSG_MONEY" and XPGoldDB.settingsKeys.enableGoldTracking then
        local msg = ...
        local gold = tonumber(string.match(msg, "(%d+) Gold")) or 0
        local silver = tonumber(string.match(msg, "(%d+) Silver")) or 0
        local copper = tonumber(string.match(msg, "(%d+) Copper")) or 0
        XPGoldDB.gold = (XPGoldDB.gold or 0) + gold
        XPGoldDB.silver = (XPGoldDB.silver or 0) + silver
        XPGoldDB.copper = (XPGoldDB.copper or 0) + copper
        if XPGoldDB.copper >= 100 then
            XPGoldDB.silver = XPGoldDB.silver + math.floor(XPGoldDB.copper / 100)
            XPGoldDB.copper = XPGoldDB.copper % 100
        end
        if XPGoldDB.silver >= 100 then
            XPGoldDB.gold = XPGoldDB.gold + math.floor(XPGoldDB.silver / 100)
            XPGoldDB.silver = XPGoldDB.silver % 100
        end
    elseif event == "PLAYER_MONEY" then
        local msg = ...
        -- print(event)
        -- print("debug: " .. msg)
    end

    if mainFrame:IsShown() then
        mainFrame.totalPlayerKills:SetText("Total Kills: ".. (XPGoldDB.kills or "0"))
        mainFrame.totalCurrency:SetText("Gold: " .. (XPGoldDB.gold or "0") .. " Silver: " .. (XPGoldDB.silver or "0") .. " Copper: " .. (XPGoldDB.copper or "0"))
    end
end
eventListenerFrame:SetScript("OnEvent", eventHandler)
eventListenerFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
eventListenerFrame:RegisterEvent("CHAT_MSG_MONEY")
eventListenerFrame:RegisterEvent("PLAYER_MONEY")