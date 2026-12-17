local addonName, ns = ...
local UI = ns.UI
local L = ns.L
local dialog
local FIELD_STEP, FIELD_HEIGHT, FIELD_TOP = 76, 50, -136

local function multiLineInput(parent, width, maxLetters)
    local holder = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    holder:SetSize(width, FIELD_HEIGHT)
    holder:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    holder:SetBackdropColor(0, 0, 0, 0.6)
    local scroll = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    box:SetWidth(width - 36)
    box:SetMaxLetters(maxLetters)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    if type(ScrollingEdit_OnTextChanged) == "function" and type(ScrollingEdit_OnCursorChanged) == "function"
        and type(ScrollingEdit_OnUpdate) == "function" then
        box:SetScript("OnTextChanged", function(self) ScrollingEdit_OnTextChanged(self, scroll) end)
        box:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged)
        box:SetScript("OnUpdate", function(self, elapsed) ScrollingEdit_OnUpdate(self, elapsed, scroll) end)
    end
    scroll:SetScrollChild(box)
    holder:EnableMouse(true)
    holder:SetScript("OnMouseDown", function() box:SetFocus() end)
    holder.box = box
    return holder
end

local function requiredLabel(key, required)
    return required and (L[key] .. " |cffff5555*|r") or L[key]
end

local function buildForm(frame, kind)
    local template = ns.Feedback.GetTemplate(kind)
    local form = CreateFrame("Frame", nil, frame)
    form:SetAllPoints()
    form:Hide()
    form.inputs = {}
    for index, field in ipairs(template.fields) do
        local y = FIELD_TOP - (index - 1) * FIELD_STEP
        local label = UI.Label(form, requiredLabel(field.label, field.required))
        label:SetPoint("TOPLEFT", 20, y)
        local input = multiLineInput(form, 600, ns.Constants.Feedback.MaxFieldLetters)
        input:SetPoint("TOPLEFT", 20, y - 18)
        form.inputs[field.id] = input.box
    end
    return form
end

local function setStatus(text, isError)
    dialog.status:SetText(text)
    if isError then dialog.status:SetTextColor(1, 0.35, 0.35) else dialog.status:SetTextColor(1, 0.82, 0) end
end

local function setLink(box, url)
    box.url = url or ""
    box:SetText(box.url)
    if box.url ~= "" then
        box:SetFocus()
        box:HighlightText()
    end
end

-- Read-only link field: Ctrl/Cmd+C confirms the copy in chat and closes the whole feedback dialog.
local function linkBox(parent, width, copiedKey)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 22)
    box:SetAutoFocus(false)
    box:SetMaxLetters(0)
    box.url = ""
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEditFocusGained", box.HighlightText)
    box:SetScript("OnKeyDown", function(self, key)
        if key ~= "C" or self.url == "" or dialog.closing then return end
        local modifier = (type(IsControlKeyDown) == "function" and IsControlKeyDown())
            or (type(IsMetaKeyDown) == "function" and IsMetaKeyDown())
        if not modifier then return end
        dialog.closing = true
        ns:Message(copiedKey)
        -- Let the client finish its native copy before focus is lost.
        C_Timer.After(0.1, function()
            dialog.closing = false
            dialog:Hide()
        end)
    end)
    box:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        self:SetText(self.url) -- Read-only: the link is only meant to be copied.
        self:HighlightText()
    end)
    return box
end

local function createNotice(frame)
    local notice = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    notice:Hide()
    notice:SetSize(560, 200)
    notice:SetPoint("CENTER")
    notice:SetFrameLevel(frame:GetFrameLevel() + 50)
    notice:EnableMouse(true)
    notice:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    notice:SetBackdropColor(0.10, 0.06, 0.06, 1)
    notice:SetBackdropBorderColor(1, 0.35, 0.35)
    local header = UI.Label(notice, L.FEEDBACK_TOO_LONG_HEADER, 16)
    header:SetPoint("TOPLEFT", 20, -16)
    header:SetTextColor(1, 0.35, 0.35)
    notice.message = UI.Label(notice, "")
    notice.message:SetPoint("TOPLEFT", 20, -44)
    notice.message:SetWidth(520)
    notice.message:SetWordWrap(true)
    notice.urlBox = linkBox(notice, 514, "FEEDBACK_COPIED_EMPTY")
    notice.urlBox:SetPoint("TOPLEFT", 26, -120)
    notice.backButton = UI.Button(notice, L.FEEDBACK_BACK, 140, function() notice:Hide() end)
    notice.backButton:SetPoint("BOTTOMRIGHT", -18, 14)
    return notice
end

local function selectKind(kind)
    dialog.kind = kind
    for formKind, form in pairs(dialog.forms) do
        form:SetShown(formKind == kind)
        if formKind == kind then dialog.tabs[formKind]:Disable() else dialog.tabs[formKind]:Enable() end
    end
    dialog.notice:Hide()
    setLink(dialog.urlBox, "")
    setStatus(L.FEEDBACK_INTRO)
end

local function generate()
    local kind, values = dialog.kind, {}
    for id, box in pairs(dialog.forms[kind].inputs) do values[id] = box:GetText() end
    local title = dialog.titleBox:GetText()
    local missing = ns.Feedback.Missing(kind, title, values)
    if #missing > 0 then
        local names = {}
        for index, key in ipairs(missing) do names[index] = L[key] end
        setLink(dialog.urlBox, "")
        setStatus(L.FEEDBACK_MISSING:format(table.concat(names, ", ")), true)
        return
    end
    local url, tooLong = ns.Feedback.BuildURL(kind, title, values, not not dialog.diagnostics:GetChecked())
    if tooLong then
        setLink(dialog.urlBox, "")
        setStatus(L.FEEDBACK_TOO_LONG_STATUS, true)
        local kindName = kind == "bug" and L.FEEDBACK_BUG or L.FEEDBACK_FEATURE
        dialog.notice.message:SetText(L.FEEDBACK_TOO_LONG:format(ns.Constants.Feedback.MaxURLLength, kindName))
        dialog.notice:Show()
        setLink(dialog.notice.urlBox, url)
        return
    end
    setLink(dialog.urlBox, url)
    setStatus(L.FEEDBACK_READY)
end

local function createDialog()
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    dialog = frame
    frame:Hide()
    frame:SetSize(640, 760)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    frame:SetBackdropColor(0.06, 0.07, 0.10, 0.98)
    local header = UI.Label(frame, L.TITLE .. " — " .. L.FEEDBACK_HEADER, 18)
    header:SetPoint("TOPLEFT", 20, -16)

    frame.tabs, frame.forms = {}, {}
    for index, kind in ipairs({ "bug", "feature" }) do
        local key = kind == "bug" and "FEEDBACK_BUG" or "FEEDBACK_FEATURE"
        local tab = UI.Button(frame, L[key], 180, function() selectKind(kind) end)
        tab:SetPoint("TOPLEFT", 20 + (index - 1) * 190, -44)
        frame.tabs[kind] = tab
        frame.forms[kind] = buildForm(frame, kind)
    end

    local titleLabel = UI.Label(frame, requiredLabel("FEEDBACK_TITLE", true))
    titleLabel:SetPoint("TOPLEFT", 20, -84)
    frame.titleBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    frame.titleBox:SetSize(594, 22)
    frame.titleBox:SetPoint("TOPLEFT", 26, -100)
    frame.titleBox:SetAutoFocus(false)
    frame.titleBox:SetMaxLetters(ns.Constants.Feedback.MaxTitleLetters)
    frame.titleBox:SetScript("OnEscapePressed", frame.titleBox.ClearFocus)

    frame.diagnostics = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    frame.diagnostics:SetSize(26, 26)
    frame.diagnostics:SetPoint("TOPLEFT", 16, -516)
    frame.diagnostics:SetChecked(true)
    local diagnosticsLabel = UI.Label(frame.diagnostics, L.FEEDBACK_DIAGNOSTICS)
    diagnosticsLabel:SetPoint("LEFT", frame.diagnostics, "RIGHT", 4, 0)
    frame.diagnostics:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.FEEDBACK_DIAGNOSTICS, 1, 0.82, 0)
        GameTooltip:AddLine(L.FEEDBACK_DIAGNOSTICS_TOOLTIP, 1, 1, 1, true)
        GameTooltip:AddLine(ns.Feedback.GetDiagnostics(), 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    frame.diagnostics:SetScript("OnLeave", function() GameTooltip:Hide() end)

    frame.privacy = UI.Label(frame, L.FEEDBACK_PRIVACY)
    frame.privacy:SetPoint("TOPLEFT", 20, -548)
    frame.privacy:SetWidth(600)
    frame.privacy:SetWordWrap(true)

    frame.generateButton = UI.Button(frame, L.FEEDBACK_GENERATE, 220, generate)
    frame.generateButton:SetPoint("TOPLEFT", 20, -610)
    frame.status = UI.Label(frame, "")
    frame.status:SetPoint("TOPLEFT", 20, -642)
    frame.status:SetWidth(600)
    frame.status:SetWordWrap(true)

    frame.urlBox = linkBox(frame, 594, "FEEDBACK_COPIED")
    frame.urlBox:SetPoint("TOPLEFT", 26, -692)
    frame.notice = createNotice(frame)

    frame.closeButton = UI.Button(frame, L.CLOSE, 100, function() frame:Hide() end)
    frame.closeButton:SetPoint("BOTTOMRIGHT", -18, 14)
    RegisterGameMenuEscHandler(GameMenuEscPriority.AddOn, function()
        if not frame:IsShown() then return false end
        if frame.notice:IsShown() then frame.notice:Hide() else frame:Hide() end
        return true
    end)
    return frame
end

function UI:OpenFeedback(kind)
    if not dialog then self.feedbackDialog = createDialog() end
    selectKind(ns.Feedback.GetTemplate(kind) and kind or "bug")
    dialog:Show()
end

ns:RegisterCallback("OPEN_FEEDBACK", function(kind) UI:OpenFeedback(kind) end)
