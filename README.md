# XPGoldTracker

Lightweight XP and gold tracking for **World of Warcraft: Forever** (Interface 16001, Patch 1.60.1).

Full guide with screenshots: https://github.com/rerlache/wow-addon-xpgoldtracker

## Features

- XP window: progress, XP per hour, rested bonus, time to level, and approximate mob kills to level.
- Gold window: cash income, expenses, gold per hour, and estimated value of looted items (vendor price or optional Auctionator/TradeSkillMaster prices), for the farm session and lifetime.
- Played time in total and at the current level.
- Locally saved per-character identity, zone statistics, and the last played-time response.
- Optional, export-only RHToolsCore adapter for session and lifetime snapshots. The addon does not upload data or import server data.
- Settings under **Esc → Options → AddOns → XPGoldTracker**, via the minimap button, or with `/xgt`.
- Frames can let mouse clicks pass through to the game world, so you can click NPCs behind them.
- English and German.

## Installation

Extract the archive into `Interface/AddOns` of your Forever client. The folder must be named `XPGoldTracker` and contain `XPGoldTracker.toc` directly.

RHToolsCore is optional; XPGoldTracker works independently. Its adapter requires a compatible, loadable RHToolsCore registration API. The inspected RHToolsCore 1.0.0 source still has a Lua 5.1 syntax error in `Validation.lua` and drops adapter error details; its maintainer needs to fix these issues.

Upgrading from **XPGoldGained**? Your saved data is not transferred automatically. See "Upgrading from XPGoldGained" in the full guide before you start the game.

## Commands

| Command | Action |
|---|---|
| `/xgt` or `/xgt config` | Open settings |
| `/xgt toggle` | Show or hide both windows |
| `/xgt xp` / `/xgt gold` | Toggle the XP / gold window |
| `/xgt reset` | Start a new gold farm session (XP and lifetime totals are kept) |
| `/xgt bug` / `/xgt feature` | Report a bug or suggest a feature |
| `/xgt help` | Show all commands |

## Tips

- **Click through frames:** lock a frame in its settings or right-click menu. Locked frames let clicks pass through; hold Alt (configurable under General settings) to move them or open their menu.
- **Session:** `/reload` keeps your session; logging in again starts a new one.
- **Saved data:** WoW writes the character's data to disk on logout, reload, or exit. Zone durations are wall time; the separate farm clock excludes stopped or disabled gold tracking.
- **Sync:** snapshots are cumulative, not deltas. Repeated exports must never be added together. The export format and conflict rules are in the full guide.
- **Feedback:** `/xgt bug` creates a prefilled GitHub link. Copy it with Ctrl+C and open it in your browser. Check your text for private information before submitting the public issue; bug reports include addon and client versions even when diagnostics are disabled.

## Project structure

`Core/` contains infrastructure and integration; `Modules/` contains tracking and commands; `UI/` and `Locales/` contain presentation and translations. `Media/` holds runtime artwork, `Assets/` holds documentation images, `tests/` contains regression tests, and `scripts/` contains release tools. See `CONTRIBUTING.md` in the repository for development details.

## Links

- Full guide: https://github.com/rerlache/wow-addon-xpgoldtracker
- Issues and feature requests: https://github.com/rerlache/wow-addon-xpgoldtracker/issues
- Changelog: `CHANGELOG.md` in this folder

XPGoldTracker is distributed under the MIT License (see `LICENSE`).
