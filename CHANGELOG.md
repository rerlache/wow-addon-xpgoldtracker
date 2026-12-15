# Changelog

## Unreleased

- Show current XP at the left of the progress bar and add a rested-XP bonus segment with its actual bonus amount.
- Refresh the gold window with sections and colored farm-session loot counts by item quality; preserve older unclassified counts during the schema-5 migration.
- Show an approximate mob count to the next level based on up to the last ten recognized XP-awarding kills.
- Rename the addon, installation folder, and release artifact from XPGoldGained to XPGoldTracker.
- Add `/xgt` commands while preserving existing `/xgg` aliases.
- Document the one-time per-character SavedVariables file copy required when upgrading; preserve `XPGoldDB` and migrate existing data additively.
- Add KiwiFarm-style two-column GoldFrame with a right-click reset/settings menu.
- Track looted item counts and vendor values separately from cash, migrate SavedVariables to schema 4, and move matched vendor sales from item value to actual cash without double-counting.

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

This release requires the Forever smoke tests documented in [README.md](README.md) before publication. Automated tests cannot verify protected UI or actual client API behavior.