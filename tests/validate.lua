-- Run from the repository root with Lua 5.1. No WoW installation required.
---@diagnostic disable-next-line: undefined-global
local io, loadfile = io, loadfile
local expected = {
    "Locales/enUS.lua", "Locales/deDE.lua", "Core/Constants.lua", "Core/Utils.lua",
    "Core/Init.lua", "Core/Compatibility.lua", "Core/Database.lua", "Core/Sync.lua", "Modules/Zones/ZoneTracking.lua",
    "Modules/XP/XPTracking.lua", "Modules/Gold/GoldTracking.lua",
    "Modules/Sessions/PlayedTime.lua", "Core/Events.lua", "Core/Feedback.lua",
    "Modules/Commands/SlashCommands.lua",
    "UI/Widgets.lua", "UI/MinimapButton.lua", "UI/Settings.lua", "UI/GoldFrame.lua", "UI/XPFrame.lua",
    "UI/FeedbackDialog.lua",
}
local files, metadata, seen = {}, {}, {}
for line in io.lines("XPGoldTracker.toc") do
    local key, value = line:match("^##%s*([^:]+):%s*(.-)%s*$")
    if key then
        assert(not metadata[key], "Duplicate TOC metadata: " .. key)
        metadata[key] = value
    else
        local path = line:match("^%s*([^#%s].-)%s*$")
        if path then
            path = path:gsub("\\", "/")
            assert(not seen[path], "Duplicate TOC entry: " .. path)
            assert(not path:find("%.%.") and path:match("^[%w_/-]+%.lua$"), "Unexpected runtime path: " .. path)
            seen[path] = true
            files[#files + 1] = path
        end
    end
end
assert(metadata.Interface == "16001", "Target must remain Forever Interface 16001")
assert(metadata.Title == "XPGoldTracker", "Incorrect addon title")
assert(metadata.SavedVariables == "XPGoldTrackerDB", "Account data scope changed")
assert(metadata.SavedVariablesPerCharacter == "XPGoldDB", "Character data scope changed")
assert(metadata.OptionalDeps == "Auctionator, TradeSkillMaster", "Optional addon dependencies missing")
local major, minor, patch = (metadata.Version or ""):match("^(%d+)%.(%d+)%.(%d+)$")
assert(major and (major == "0" or major:sub(1, 1) ~= "0")
    and (minor == "0" or minor:sub(1, 1) ~= "0")
    and (patch == "0" or patch:sub(1, 1) ~= "0"), "Invalid TOC version")
assert((metadata["X-Curse-Project-ID"] or ""):match("^[1-9]%d*$")
    and metadata["X-Curse-Project-ID"] ~= "999999", "Invalid CurseForge project ID")
local iconPath = assert(metadata.IconTexture, "Missing IconTexture"):match("^Interface\\AddOns\\XPGoldTracker\\(.+)$")
assert(iconPath and not iconPath:find("%."), "IconTexture must point into the addon folder without an extension")
local iconFile = io.open(iconPath:gsub("\\", "/") .. ".tga", "rb")
assert(iconFile, "IconTexture file is missing: " .. iconPath .. ".tga")
iconFile:close()
assert(#files == #expected, "Unexpected number of runtime files")
for index, path in ipairs(files) do
    assert(path == expected[index], "Unexpected load order: " .. path)
    assert(loadfile(path)) -- Syntax-check with the actual Lua 5.1 compiler.
    local handle = assert(io.open(path, "rb"))
    local text = handle:read("*a"); handle:close()
    assert(text:find("local addonName, ns = ...", 1, true), "Missing local namespace: " .. path)
    assert(not text:find("%f[%w_]_G%f[^%w_]"), "Global-table access in runtime code: " .. path)
    assert(not text:find("[^%w_]print%s*%("), "Raw chat print in: " .. path)
    assert(not text:find("CombatLogGetCurrentEventInfo", 1, true), "Retired combat log in: " .. path)
    if path:match("^Core/") or path:match("^Modules/") then
        assert(not text:find("ns.UI", 1, true), "Core/UI coupling: " .. path)
    end
    if path:match("^UI/") then
        assert(not text:find("RegisterEvent", 1, true), "Game event registration in UI: " .. path)
        assert(not text:find("XPGoldDB", 1, true), "Raw SavedVariables in UI: " .. path)
    end
end
for _, path in ipairs({ "tests/run.lua", "tests/support/wow.lua", "tests/validate.lua" }) do
    assert(not seen[path], "Tests must not be loaded in WoW")
    assert(loadfile(path))
end
io.write(string.format("Validated %d runtime files: TOC, load order, Lua 5.1 syntax, and architecture.\n", #files))
