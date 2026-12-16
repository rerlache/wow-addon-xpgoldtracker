# Changelog

## 1.1.0

- Split XP and gold tracking into independently configurable modules with dynamically registered events.
- Add XP and gold hourly rates that exclude time while tracking is disabled.
- Estimate eligible item values using optional Auctionator and TradeSkillMaster prices, with vendor-price safeguards and sale reconciliation.
- Show remaining item value by quality and migrate existing SavedVariables without discarding historical counts.
- Group module settings and add tracking and visibility controls to each module's settings page.
- Add independent Auctionator and TradeSkillMaster pricing controls to Gold settings.
- Allow choosing the TSM AuctionDB price source.
- Let players show or hide individual GoldFrame rows using its grouped context menu.
- Remove the separate lifetime items-held row; its value remains included in the lifetime total.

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
