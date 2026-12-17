local addonName, ns = ...
local Feedback = {}
ns.Feedback = Feedback
local config = ns.Constants.Feedback
local report = config.Report

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function encode(value)
    -- Explicit ASCII class: %w can match bytes >= 128 depending on the C locale.
    value = value:gsub("\r\n", "\n"):gsub("([^A-Za-z0-9%-%._~ ])", function(char)
        return ("%%%02X"):format(char:byte())
    end)
    return (value:gsub(" ", "+"))
end

-- Cuts at a UTF-8 character boundary so the browser never receives a broken byte sequence.
local function truncate(value, length)
    if length <= 0 then return "" end
    while length > 0 do
        local nextByte = value:byte(length + 1)
        if not nextByte or nextByte < 128 or nextByte > 191 then break end
        length = length - 1
    end
    return value:sub(1, length)
end

function Feedback.GetTemplate(kind)
    return config.Templates[kind]
end

function Feedback.Open(kind)
    if not config.Templates[kind] then kind = "bug" end
    ns:FireCallback("OPEN_FEEDBACK", kind)
end

function Feedback.Missing(kind, title, values)
    local template, missing = config.Templates[kind], {}
    if not template then return missing end
    if trim(title) == "" then missing[#missing + 1] = "FEEDBACK_TITLE" end
    for _, field in ipairs(template.fields) do
        if field.required and trim(values and values[field.id]) == "" then missing[#missing + 1] = field.label end
    end
    return missing
end

local function clientText()
    local version, build, interface = ns.API.GetClientInfo()
    return report.clientFormat:format(version or report.unknown, build or report.unknown, interface or report.unknown)
end

function Feedback.GetDiagnostics()
    local pricing = {}
    for _, name in ipairs({ "Auctionator", "TradeSkillMaster" }) do
        if ns.API.IsAddonInstalled(name) then pricing[#pricing + 1] = name end
    end
    return table.concat({
        report.header,
        report.addon:format(ns.API.GetAddonVersion() or report.unknown),
        report.client:format(clientText()),
        report.locale:format(tostring(GetLocale and GetLocale() or report.unknown)),
        report.character:format(tostring(ns.API.GetUnitLevel() or report.unknown),
            ns.API.GetPlayerClass() or report.unknown),
        report.pricing:format(#pricing > 0 and table.concat(pricing, ", ") or report.none),
    }, "\n")
end

local function assemble(template, title, fields)
    local parts = {
        config.IssueURL, "?template=", encode(template.file),
        "&title=", encode(template.titlePrefix .. title),
    }
    for _, entry in ipairs(fields) do
        if entry.value ~= "" then
            parts[#parts + 1] = "&" .. entry.id .. "=" .. encode(entry.value)
        end
    end
    return table.concat(parts)
end

-- Returns a prefilled issue-form URL. When the user's text would exceed the URL limit, returns a short
-- link to a new issue (title, versions, and diagnostics only) and true, so the text is entered in the browser.
function Feedback.BuildURL(kind, title, values, includeDiagnostics)
    local template = config.Templates[kind]
    if not template then return nil end
    values = values or {}
    -- The UI limits titles by characters; a UTF-8 character takes up to four bytes.
    title = truncate(trim(title), config.MaxTitleLetters * 4)
    local diagnostics = includeDiagnostics and Feedback.GetDiagnostics() or ""
    local function build(withUserText)
        local fields = {}
        if template.versionField then
            fields[#fields + 1] = { id = template.versionField, value = ns.API.GetAddonVersion() or report.unknown }
        end
        if template.clientField then
            fields[#fields + 1] = { id = template.clientField, value = clientText() }
        end
        for _, field in ipairs(template.fields) do
            local value = withUserText and trim(values[field.id]) or ""
            if field.id == template.diagnosticsField and diagnostics ~= "" then
                value = value == "" and diagnostics or (value .. "\n\n" .. diagnostics)
            end
            fields[#fields + 1] = { id = field.id, value = value }
        end
        return assemble(template, title, fields)
    end
    local url = build(true)
    if #url <= config.MaxURLLength then return url, false end
    return build(false), true
end