# World of Warcraft Addon Development Instructions

## 1. Target Client & API Environment

- **Target Client:** World of Warcraft: Forever (`## Interface: 16001` / Patch 1.60.1).
- **Engine & API:** Forever runs on the modern Retail 12.0+ (Midnight) engine, **NOT** Classic Era.
  - Always use modern `C_*` namespaces (`C_Spell`, `C_Container`, `C_AddOns`, `C_Timer`, `C_Item`, `C_Map`, `C_UnitAuras`) and modern `(self, event, ...)` handler signatures.
  - Never call removed or protected legacy globals directly (`GetItemSpell`, `GetItemInfo`, `GetItemCount`, `GetSpellInfo`, `GetContainerItemInfo`, `GetAddOnMetadata`, `InterfaceOptions_AddCategory`) or rely on removed `COMBAT_LOG_EVENT_UNFILTERED` payloads. Always wrap cross-client helpers through `C_*` compatibility wrappers.
  - Respect Midnight Secret Value restrictions: never perform arithmetic, string formatting, or comparisons on potentially secret values without `issecretvalue()` checks.
  - Do not reference Retail-only systems absent in Forever (Warbanks, Mythic+, Dragonriding, or Retail-only continents/currencies).

## 2. Addon Folder Architecture & Load Order

Maintain strict separation of concerns across these directories:

```text
<AddonName>/
├── <AddonName>.toc        # Metadata, SavedVariables, and strict file load order
├── Libs/                  # Third-party libraries (LibStub, CallbackHandler, etc.) - READ ONLY
├── Media/                 # Custom textures (.tga/.blp), icons, and fonts (.ttf)
├── Locales/               # Localization key-value tables only (no logic or frames)
│   ├── enUS.lua           # Base English locale with __index fallback (loads first)
│   └── deDE.lua           # Additional translations
├── Core/                  # Data, SavedVariables, events, business logic, slash commands
│   ├── Constants.lua      # Static IDs, enums, color palettes, and default config values
│   ├── Utils.lua          # Pure helper functions (table/string/time helpers)
│   ├── Init.lua           # Addon namespace setup, internal callbacks, and SavedVariables init
│   ├── Database.lua       # Data persistence, schema migrations, queries, and mutations
│   └── Events.lua         # Blizzard event registration, throttling, and dispatch
└── UI/                    # Frames, templates, widgets, options, minimap button, and visuals
    ├── Widgets.lua        # Reusable UI components, custom buttons, rows, and tooltips
    ├── MinimapButton.lua  # Draggable minimap button positioned outside the minimap rim
    ├── Options.lua        # (or Settings.lua) Addon configuration & Blizzard Settings registration
    └── MainFrame.lua      # Primary window creation, layout, and callback listeners
```

### Architectural Rules

- **Decoupled `Core/` <-> `UI/` Communication:**
  - `Core/` must **never** call `ns.UI` directly or create frames/font strings.
  - `UI/` must **never** mutate `SavedVariables` directly or register raw Blizzard game events.
  - `Core/` broadcasts state changes via internal callbacks (`ns:FireCallback("EVENT_NAME", payload)`); `UI/` subscribes via `ns:RegisterCallback("EVENT_NAME", handler)`.
- **Dynamic Asset Paths:**
  - Never hardcode `"Interface\\AddOns\\AddonName\\..."`; always build paths dynamically with `("Interface\\AddOns\\%s\\Media\\..."):format(addonName)` (or root icon path if referenced in `.toc`).
- **Localization:**
  - Never hardcode user-facing strings in `Core/` or `UI/`; always reference `ns.L["KEY_NAME"]` and keep all locale files (e.g., `enUS.lua` and `deDE.lua`) synchronized.
- **Third-Party `Libs/` & Existing Assets/Tests:**
  - Never modify files inside `Libs/`.
  - If the repository includes `Assets/` (docs/README media) or `spec/` (automated tests), keep `Assets/` out of the `.toc` and update `spec/` tests whenever changing `Core/` logic.
- **Documentation (two READMEs):**
  - `.github/README.md` is the full guide with screenshots shown on GitHub; the root `README.md` is a short, image-free summary shipped in the addon archive.
  - Whenever a change affects users (features, commands, settings, installation, or behavior), update `.github/README.md` and, if the change touches anything summarized there, the root `README.md` too. Keep commands and installation steps consistent between both.
  - Never add images or relative links to `Assets/` in the root `README.md`; links in `.github/README.md` must be relative to `.github/` (e.g., `../Assets/...`).

## 3. `.toc` Synchronization Rules

Whenever creating, renaming, or deleting any `.lua` or `.xml` file, immediately update `<AddonName>.toc` in this exact load order:

1. `Libs\` embeds (if present)
2. `Locales\enUS.lua`, followed by remaining `Locales\` files
3. `Core\Constants.lua` -> `Core\Utils.lua` -> `Core\Init.lua` -> remaining `Core\` files
4. `UI\Widgets.lua` -> `UI\MinimapButton.lua` -> `UI\Options.lua` (or `UI\Settings.lua`) -> `UI\MainFrame.lua` -> remaining `UI\` files

## 4. Lua 5.1 Hygiene, Migrations & Taint Prevention

- Share state across files exclusively via `local addonName, ns = ...`.
- Scope all variables and functions with `local`; never pollute `_G` except declared `SavedVariables` and `SLASH_*` globals.
- Always include a `schemaVersion` in `SavedVariables` defaults so future updates migrate existing user data safely instead of wiping it (never overwrite or merge legacy data formats without explicit migration logic).

## 5. Performance, Data Lifecycle & Developer Standards

- **SavedVariables Timing:**
  - Never read or write `SavedVariables` at file load time; initialize and run `schemaVersion` migrations inside the `ADDON_LOADED` handler when `arg1 == addonName`.
  - Enforce retention caps/pruning on historical logs so `SavedVariables` stay lightweight across `/reload`.
  - Never pass user-supplied import strings to `loadstring()`.
- **UI & Performance:**
  - Build frames in **pure Lua** unless XML is explicitly requested.
  - **Lazy-load heavy UI:** Defer creating `MainFrame` and child widgets until first shown (`Show()` / slash command), never during `PLAYER_LOGIN`.
  - Use Blizzard's modern `ScrollBox` API (`CreateScrollBoxListLinearView` + `ScrollUtil`) for scrollable lists instead of legacy `FauxScrollFrame`.
  - Avoid allocating tables (`{}`) or anonymous closures inside `OnUpdate` or high-frequency events; reuse tables via `wipe()`.
- **Debugging & Slash Commands:**
  - Never leave raw `print()` calls in code; use `ns:Debug(...)` gated by `db.debug` and prefix user messages with `|cff00ccff[<AddonName>]|r`.
  - Register slash commands cleanly via `SLASH_<ADDONNAME>1` and route subcommands (`toggle`, `config`, `reset`, `debug`) through a single handler in `Core/`.

## 6. Preventing `[ADDON_ACTION_BLOCKED]` & UI Taint

- **Never Call Protected Functions Directly:**
  - **NEVER** call `CastSpellByName`, `CastSpell`, `UseItemByName`, `UseContainerItem`, `C_Container.UseContainerItem`, `RunMacroText`, or `TargetUnit` directly from Lua `OnClick` handlers.
  - All spell casts and item uses **must** go through a button inheriting `SecureActionButtonTemplate` configured out of combat with `type = "spell"`, `type = "item"`, or `type = "macro"` + `macrotext`, and `button:RegisterForClicks("AnyUp", "AnyDown")`.
- **Strict `InCombatLockdown()` Guard & Deferred Queue:**
  - **NEVER** call `:SetAttribute()`, `:Show()`, `:Hide()`, `:ClearAllPoints()`, `:SetPoint()`, `:SetSize()`, or `:SetParent()` on any `SecureActionButtonTemplate` frame—or any ancestor frame containing a secure button—while `InCombatLockdown()` is `true`.
  - Pause combat-sensitive checks when `InCombatLockdown()` or `UnitIsDeadOrGhost("player")` is `true`, set a pending flag, and flush deferred updates on `PLAYER_REGEN_ENABLED`.
- **Zero Taint Practices:**
  - Never overwrite or directly hook Blizzard global functions (`hooksecurefunc` only).
  - Never write to `_G` tables, Blizzard frame properties, or protected CVars from addon code.

## 7. Standard UI Integration: Game Options & Minimap Button

Every addon with user settings or a main window must include both Blizzard Game Options registration and a draggable minimap button:

- **Blizzard Game Options -> AddOns Integration (`UI/Options.lua` or `UI/Settings.lua`):**
  - **Check existing files first:** Inspect `UI/` and the `.toc` to see whether the addon already uses `UI/Options.lua` or `UI/Settings.lua`, and place all options logic in that existing file rather than creating a duplicate. If neither exists and the addon has configurable options, create `UI/Options.lua`.
  - If the addon has configurable options, register them under **Escape -> Options -> AddOns** using Blizzard's modern `Settings` API (`Settings.RegisterCanvasLayoutCategory(optionsFrame, addonDisplayName)` or `Settings.RegisterVerticalLayoutCategory(addonDisplayName)` followed by `Settings.RegisterAddOnCategory(category)`).
  - Never use removed legacy functions (`InterfaceOptions_AddCategory`, `InterfaceOptionsFrame_OpenToCategory`).
  - Expose a helper `ns.UI:OpenOptions()` that calls `Settings.OpenToCategory(category:GetID())`, guarding with `InCombatLockdown()` first so opening Blizzard's Settings panel in combat never causes taint or blocked actions.
- **Draggable Minimap Button Outside the Rim (`UI/MinimapButton.lua`):**
  - Always create a draggable minimap button parented to `Minimap` (`31x31` or `32x32` size, `Minimap-TrackingBorder` ring overlay, and addon icon texture).
  - Position it **slightly outside the minimap edge** using polar coordinates (`radius = 104`, `x = math.cos(angle) * 104`, `y = math.sin(angle) * 104` relative to `Minimap` center) rather than inside or overlapping the map face.
  - Persist the saved angle (e.g., `db.minimapAngle`, defaulting to `math.rad(220)`) and optional visibility toggle (`db.hideMinimapButton`) in `SavedVariables`.
  - Support dragging smoothly around the `Minimap` circumference via `OnDragStart`/`OnDragStop` + `GetCursorPosition()` `math.atan2` calculation, plus `LeftButton` (toggle main frame) and `RightButton` (open options or secondary view) clicks with a `GameTooltip`.
