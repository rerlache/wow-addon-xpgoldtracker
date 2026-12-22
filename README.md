# XPGoldTracker

Lightweight XP and gold tracking for **World of Warcraft: Forever** (Interface 16001, Patch 1.60.1).

Full guide with screenshots: https://github.com/rerlache/wow-addon-xpgoldtracker

## Features

- XP window: progress, XP per hour, rested bonus, time to level, and approximate mob kills to level.
- Gold window: cash income, expenses, gold per hour, and estimated value of looted items (vendor price or optional Auctionator/TradeSkillMaster prices), for the farm session and lifetime.
- Played time in total and at the current level.
- Locally saved per-character identity, zone statistics, and the last played-time response.
- Settings under **Esc → Options → AddOns → XPGoldTracker**, via the minimap button, or with `/xgt`.
- Frames can let mouse clicks pass through to the game world, so you can click NPCs behind them.
- English and German.

## Installation

Extract the archive into `Interface/AddOns` of your Forever client. The folder must be named `XPGoldTracker` and contain `XPGoldTracker.toc` directly.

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
| `/xgtsync <UUID>` | Connect web synchronization with a UUID |
| `/xgtsync off` | Disconnect web synchronization |
| `/xgtsync status` | Show the current connection status |
| `/xgtsync reset` | Reset the web synchronization connection |

## Tips

- **Click through frames:** lock a frame in its settings or right-click menu. Locked frames let clicks pass through; hold Alt (configurable under General settings) to move them or open their menu.
- **Session:** `/reload` keeps your session; logging in again starts a new one.
- **Saved data:** WoW writes the character's data to disk on logout, reload, or exit. Zone durations are wall time; the separate farm clock excludes stopped or disabled gold tracking.
- **Sync:** use `/xgtsync <UUID>` to connect, `/xgtsync off` to disconnect, `/xgtsync status` for status, or `/xgtsync reset` to clear the connection. The same controls are available under Settings → Web Synchronization. An external reader can use the saved data after WoW writes it. RHWoWSync is optional and the addon remains fully standalone.
- **Feedback:** `/xgt bug` creates a prefilled GitHub link. Copy it with Ctrl+C and open it in your browser. Check your text for private information before submitting the public issue; bug reports include addon and client versions even when diagnostics are disabled.

## Project structure

`Core/` contains infrastructure; `Modules/` contains tracking and commands; `UI/` and `Locales/` contain presentation and translations. `Media/` holds runtime artwork, `Assets/` holds documentation images, `tests/` contains regression tests, and `scripts/` contains release tools. See `CONTRIBUTING.md` in the repository for development details.

## Links

- Full guide: https://github.com/rerlache/wow-addon-xpgoldtracker
- Issues and feature requests: https://github.com/rerlache/wow-addon-xpgoldtracker/issues
- Changelog: `CHANGELOG.md` in this folder

XPGoldTracker is distributed under the MIT License (see `LICENSE`).
