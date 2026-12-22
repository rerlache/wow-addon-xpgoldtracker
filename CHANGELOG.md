# Changelog

## Unreleased

## 2.1.1

- Replace the conflicting `/rhaddonSync` command with `/xgtsync` and add UUID validation, status/off/reset actions, and shared sync connection management.
- Add a Web Synchronization settings page with connection status, connect/disconnect controls, and confirmed reset.

## 2.1.0

- Remove the discontinued RHToolsCore adapter; existing SavedVariables and external readers remain supported.
- Organize tracking and commands under `Modules/` and move regression tests to `tests/`, preserving runtime load order and saved data.
- Fix missing sync command messages and prevent recursion when a translation is missing.
- Store characters together in account-wide SavedVariables, keyed by GUID; copy existing per-character data on each character's first login.
- Pause initialization until a GUID is available and preserve conflicting or already-migrated data without merging.

## 2.0.0

- Add an optional export-only RHToolsCore adapter with stable XP/gold session IDs and cumulative snapshots; imports are rejected and no upload is performed. The inspected RHToolsCore 1.0.0 source requires further Lua 5.1 and error-propagation fixes.
- Repair merged startup initialization and retain delayed GUID handling and optional adapter registration.
- Prepare local per-character data for a future read-only sync integration; no data is uploaded.
- Save character GUID and metadata, retry missing GUIDs, and flag conflicting identities.
- Track XP, gold, recognized kills, loot, and time by zone, with bounded storage and unknown-zone fallback.
- Attribute remaining item values to their loot zones, including revaluations and merchant sales.
- Persist the latest played-time response and session save times; migrate existing SavedVariables without losing counters.
- Split XP and gold tracking into independently configurable modules with dynamically registered events.
- Add XP and gold hourly rates that exclude time while tracking is disabled.
- Estimate eligible item values using optional Auctionator and TradeSkillMaster prices, with vendor-price safeguards and sale reconciliation.
- Show remaining item value by quality and migrate existing SavedVariables without discarding historical counts.
- Group module settings and add tracking and visibility controls to each module's settings page.
- Add independent Auctionator and TradeSkillMaster pricing controls to Gold settings.
- Select multiple Auctionator and TSM price sources per quality in the GoldFrame menu, with the vendor price always active.
- Show the remaining item count alongside each loot-quality value.
- Move the session clock into the farm section and make the Items quality breakdown collapsible.
- Let players show or hide individual GoldFrame rows using its grouped context menu.
- Expose the GoldFrame display and item-price menus in Gold settings.
- Add localized tooltips for settings controls and labels.
- Add independent WoW font choices for the XP and Gold frames.
- Group the GoldFrame menu and allow pausing the farm session without stopping lifetime tracking.
- Remove the lifetime items-held row and calculate the lifetime total as cash income minus expenses.
- Open a standalone settings window from addon shortcuts to avoid returning to the game menu on close.
- Subtract expenses from the farm-session total and hourly rate, displaying negative values when applicable.
- Add an in-game bug report and feature request form (`/xgt bug`, `/xgt feature`, or General settings) that creates a prefilled GitHub issue link with optional diagnostics.
- Let locked XP and Gold frames pass mouse clicks through to the game world, with a configurable click-through mode and shared modifier key; lock frames from their settings or right-click menu.
- Show the addon artwork in the AddOn list and on the minimap button, and list the addon under the User Interface category.

## 1.0.0 (2026-12-15)

- Add a rested-XP overlay and show the current XP at the left and total XP required at the right of the XP bar.
- Estimate mobs to level from up to the 10 most recent recognized mob-kill XP awards; quest XP is excluded.
- Refresh the GoldFrame with farm-session and lifetime sections, colored loot counts by quality, and colored gold/silver/copper values.
- Track loot quality for the current farm session, preserve older unclassified counts as Unknown, and migrate SavedVariables additively to schema 5.
- Track item loot and vendor value separately from cash; matched vendor sales move item value into actual cash without double-counting.
- Add a KiwiFarm-style context menu for farm-session reset and Settings; keep the reset available in Blizzard Settings.
- Rename the addon, installation folder, and release artifact to XPGoldTracker; add `/xgt` commands while retaining the legacy `/xgg` aliases.
- Document the one-time per-character SavedVariables copy needed when upgrading from XPGoldGained.
- Add screenshot documentation and retain Forever Interface 16001.
- Include the MIT license in the release archive.

## 0.8.0

- Fix API-wrapper namespace, early logger calls, and missing game-event registration.
- Keep XP/gold sessions over UI reloads; start new sessions on relog.
- Restrict manual resets to the gold farm session, retaining XP and lifetime totals.
- Add schema-3 migrations, setting validation, future-schema protection, and explicit secret/unavailable sample handling.
- Separate Core data/events from callback-driven, lazy XP/gold windows.
- Replace duplicate frame update loops with one visible-window clock ticker; retain tracking polling only as an event-registration fallback.
- Add native Blizzard settings pages, a draggable minimap button, and English/German localization.
- Remove kill tracking from the interface while retaining old counters.
- Add Lua-5.1 regression tests, manifest/architecture validation, lint configuration, CI, and clean release packaging.
- Retain Forever Interface 16001 and per-character SavedVariables. Remove the placeholder distribution project ID.
