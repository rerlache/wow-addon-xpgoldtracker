<h1 align="center">XPGoldTracker</h1>

<p align="center">Lightweight XP and gold tracking for <strong>World of Warcraft: Forever</strong>, Interface <strong>16001</strong> (Patch 1.60.1).</p>

<p align="center">
	<a href="https://github.com/rerlache/wow-addon-xpgoldtracker/releases"><img src="https://img.shields.io/github/v/release/rerlache/wow-addon-xpgoldtracker?style=flat-square&amp;color=d4af37&amp;label=release" alt="Latest release"></a>
	<a href="https://github.com/rerlache/wow-addon-xpgoldtracker/releases"><img src="https://img.shields.io/github/downloads/rerlache/wow-addon-xpgoldtracker/total?style=flat-square&amp;color=2ea44f&amp;label=downloads" alt="Total downloads"></a>
	<a href="https://github.com/rerlache/wow-addon-xpgoldtracker/actions/workflows/validate.yml"><img src="https://img.shields.io/github/actions/workflow/status/rerlache/wow-addon-xpgoldtracker/validate.yml?branch=main&amp;style=flat-square&amp;label=build" alt="Validation workflow status"></a>
	<img src="https://img.shields.io/badge/interface-16001-blue?style=flat-square" alt="WoW interface 16001">
	<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-d4af37?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
	<a href="#xpgoldtracker">README</a> ·
	<a href="CONTRIBUTING.md">Contributing</a> ·
	<a href="LICENSE">License</a>
</p>

Forever uses a modern Retail/Midnight-based engine, not Classic Era. This addon does not claim support for other clients.

## Features

- Separate draggable XP and gold windows, created only when needed.
- XP progress with a rested-bonus overlay and exact bonus amount, session duration, remaining XP, estimated time, and approximate mob kills to the next level.
- Gold cash income and expenses, loot item counts, and vendor-sell-value estimates for unsold tracked loot, with session and lifetime totals.
- GoldFrame with separate farm and lifetime sections, colored loot-quality counts, and a right-click reset/settings menu.
- Total played time and time at the current level when supplied by the client.
- Blizzard **Options → AddOns** integration with General, XP, and Gold pages.
- Draggable minimap button outside the rim: left-click toggles both windows; right-click toggles settings.
- Per-character settings, counters, positions, and English/German localization.

Lifetime XP is retained in saved data. Gold/hour, historical logs, and additional lifetime XP views are not implemented. Existing saved kill counters are retained but are not used in the mob estimate.

## Screenshots

### In-game windows

<table>
	<tr>
		<th>XP frame</th>
		<th>Gold and XP frames</th>
	</tr>
	<tr>
		<td><a href="Assets/XPGoldTracker-XPBar.png"><img src="Assets/XPGoldTracker-XPBar.png" alt="XP frame showing level progress, played time, and mob estimate" width="100%"></a></td>
		<td><a href="Assets/XPGoldTracker-GoldFarmInfo.png"><img src="Assets/XPGoldTracker-GoldFarmInfo.png" alt="Gold frame and XP frame displayed in game" width="100%"></a></td>
	</tr>
</table>

### Settings

<table>
	<tr>
		<th>General</th>
		<th>XP frame</th>
	</tr>
	<tr>
		<td><a href="Assets/XPGoldTracker-OptionsGeneral.png"><img src="Assets/XPGoldTracker-OptionsGeneral.png" alt="General addon settings" width="100%"></a></td>
		<td><a href="Assets/XPGoldTracker-OptionsXP.png"><img src="Assets/XPGoldTracker-OptionsXP.png" alt="XP frame settings" width="100%"></a></td>
	</tr>
	<tr>
		<th colspan="2">Gold frame</th>
	</tr>
	<tr>
		<td colspan="2"><a href="Assets/XPGoldTracker-OptionsGold.png"><img src="Assets/XPGoldTracker-OptionsGold.png" alt="Gold frame settings" width="70%"></a></td>
	</tr>
</table>

### Minimap and context menu

<table>
	<tr>
		<th>Minimap button and tooltip</th>
		<th>Transparent window and right-click menu</th>
	</tr>
	<tr>
		<td><a href="Assets/XPGoldTracker-MinimapIcon.png"><img src="Assets/XPGoldTracker-MinimapIcon.png" alt="Minimap button with its interaction tooltip" width="100%"></a></td>
		<td><a href="Assets/XPGoldTracker-Transparent-Context.png"><img src="Assets/XPGoldTracker-Transparent-Context.png" alt="Transparent addon windows and the farm-session context menu" width="100%"></a></td>
	</tr>
</table>

## Installation

Extract the release archive into the Forever client's `Interface/AddOns` directory. The resulting addon folder must be named **XPGoldTracker**, containing [XPGoldTracker.toc](XPGoldTracker.toc) directly inside it. The GitHub repository name `wow-addon-xpgoldtracker` is not the installation folder name.

### Upgrading from XPGoldGained

WoW associates per-character SavedVariables **files** with the addon folder name. The Lua variable remains `XPGoldDB`, but renaming the addon does **not** make WoW automatically load the old addon's file.

1. Exit WoW completely, then back up the existing `WTF` folder. Do not copy saved data while the client is running.
2. For each character, find the old file at `<Forever client>/WTF/Account/<account>/<realm>/<character>/SavedVariables/XPGoldGained.lua`.
3. If `XPGoldTracker.lua` does **not** already exist in that same directory, **copy** `XPGoldGained.lua` to `XPGoldTracker.lua`. Leave the old file intact as a backup. Do not edit the `XPGoldDB` variable inside it. If the new file already exists, do not overwrite or merge it automatically; back up both files and decide which data to keep first.
4. Install the new `XPGoldTracker` folder and remove or disable the old `XPGoldGained` addon to avoid duplicate tracking and slash-command conflicts. Do not delete the old SavedVariables file.
5. Start WoW and check each migrated character's lifetime totals, settings, and frame positions. A login starts a new session as described below.

Fresh installations need no migration. Until the file is copied, the new addon starts with fresh character data; it cannot read the old addon's SavedVariables file by itself.

Completely restart the client after updating the manifest or file layout. For Lua-only development changes, `/reload` is sufficient. Confirm the client interface with `/dump select(4, GetBuildInfo())`; do not replace Forever's `16001` with a Retail interface number.

## Sessions and resets

| Action | XP session | Gold farm session | Lifetime totals/settings/positions |
|---|---|---|---|
| `/reload` | Kept | Kept | Kept |
| Relog / new login | New session | New session | Kept |
| Zone change | Kept | Kept | Kept |
| **New farm session** / `/xgt reset` | Kept | Reset cash, item loot count/value, expenses, and start time | Kept |

Session duration uses wall-clock time, including loading/reload time. Turning tracking off excludes gains during the disabled interval; enabling it does not backfill them. Resetting the farm session first settles any outstanding gold sample into lifetime totals. Item values use the client-provided vendor sell price; vendor sales shift matched tracked item value into actual cash so the combined total does not count the same value twice.

Loot-quality counts describe items looted during the current farm session, including items subsequently sold. They survive `/reload` and reset with the farm session. Quality information from earlier addon versions cannot be reconstructed, so previously counted items remain under **Unknown**. Newly looted items move from **Unknown** to their quality when the client supplies their item data; additional supported quality levels are grouped under **Other**.

## Commands

| Command | Action |
|---|---|
| `/xgt` or `/xgt config` or `/xgto` | Open Blizzard options |
| `/xgt toggle` | Hide both windows if either is enabled; otherwise show both |
| `/xgt xp` or `/xgtxp` | Toggle XP window |
| `/xgt gold` or `/xgtgold` | Toggle gold window |
| `/xgt reset` or `/xgtgold reset` | Start a new gold-and-item farm session; XP and lifetime totals are kept |
| `/xgt debug` | Toggle diagnostic chat output |
| `/xgt help` or `/xgt ?` | Show help |

The previous `/xgg`, `/xggo`, `/xggxp`, and `/xgggold` commands remain available as aliases, including `/xgggold reset`.

## License

XPGoldTracker is distributed under the [MIT License](LICENSE).

Background transparency is separate from text visibility: **100% means a fully transparent background**, not invisible text. Window height is increased when needed to prevent the selected font size from overlapping rows.

<details>
<summary>Compatibility and limitations</summary>

- Actual money and XP events are the primary data source. If registration fails, only the affected tracking path uses a one-second fallback. Polling sees **net changes** and cannot distinguish income from expenses occurring within the same interval.
- Missing, failing, non-finite, and secret API samples are not treated as zero. After a gap, tracking establishes a fresh baseline rather than inventing gains or losses. Changes during that gap cannot be recovered.
- More than one level between valid XP samples cannot be reconstructed without the intermediate thresholds. Known XP is retained, the session is marked incomplete, and its ETA is disabled.
- `PLAYER_ENTERING_WORLD` must supply `isInitialLogin` and `isReloadingUi`. If these flags are missing, tracking pauses with a message rather than guessing and discarding a session.
- Opening Blizzard options is blocked during combat. Ordinary addon statistics windows remain usable. Deferred category registration retries after combat without unexpectedly opening the panel.
- Future SavedVariables schema versions are left untouched and tracking is disabled. Supported old schemas migrate additively; counters and valid settings are preserved.
- Played time remains unavailable until a valid `TIME_PLAYED_MSG`. A level-up resets the local level clock without issuing ambiguous overlapping played-time requests.
- The approximate mob count uses the average XP of up to the last 10 recognized, named mob-kill messages; quest XP is excluded. It resets on level-up, reload, or when XP tracking is toggled. Unsupported or secret messages and kills awarding no XP are not counted. Client event and message formats must be verified in Forever; the estimate can be unavailable or incomplete.
- Item loot is counted from the client's localized self-loot messages. Vendor prices are not market prices; sales are reconciled conservatively from item-count drops and actual money gains while a merchant is open. Items sold outside a merchant, stored/transferred, or used are not reconciled, and untracked pre-existing inventory is not assigned item value.
- Pending quality lookups are limited to 500 item types per farm session; further items without cached quality remain **Unknown**. Quality breakdowns are farm-session statistics, not lifetime totals.

</details>

## Development and verification

Runtime files follow [XPGoldTracker.toc](XPGoldTracker.toc): locale tables, constants/utilities/bootstrap, remaining Core modules, then UI. Core owns data and game events; UI receives internal callbacks and uses public Core mutators. There are no bundled libraries.

From the repository root, use `lua5.1 spec/validate.lua`, `lua5.1 spec/run.lua`, and `luacheck Core UI Locales spec` (or `lua` when it is Lua 5.1). The manifest check also compiles runtime files and checks namespace, load order, and Core/UI separation. The isolated tests exercise cold startup, migrations, API failures/secrets, event fallback, sessions, resets, level-ups, mob XP estimates, rested XP, loot-quality counts, settings, minimap behavior, and lazy UI. They do **not** substitute for running inside Forever.

VS Code recommendations are in [.vscode/extensions.json](.vscode/extensions.json). The WoW API extension automatically resolves its installed annotation path, including version changes; do not copy another machine's extension path. Its Lua environment deliberately omits standalone file APIs; the test harness isolates those APIs explicitly. Existing personal terminal settings are not required to run tests or CI.

Build an installable archive locally with `pwsh -File scripts/Package.ps1`. It uses the manifest as an allowlist and produces an archive under `dist/` with the required top-level folder, excluding tests, CI files, and editor configuration.

Create and push an **annotated stable tag** in `vMAJOR.MINOR.PATCH` format to publish. The release workflow rejects lightweight/prerelease tags and checks the tag against the TOC version and the matching top section in `CHANGELOG.md`, then extracts those notes and runs all tests before publishing to GitHub and CurseForge for World of Warcraft: Forever. Set `X-Curse-Project-ID` in the TOC and configure the GitHub Actions secret `CF_API_TOKEN`. The CurseForge project must exist and be approved; do not create or push the release tag until the token is configured. The ordinary validation workflow runs on branch pushes, pull requests, and manual dispatch—not tag pushes—so release checks are not duplicated.

<details>
<summary>Required Forever smoke test before release</summary>

1. Back up existing character SavedVariables. Test both a fresh character database and a migrated one.
2. Verify login/reload flags with EventTrace; `/xgt debug` logs world-entry arguments.
3. Loot single and stacked items, verify delayed vendor prices, sell tracked items to a merchant, and check that actual cash plus remaining item value does not double-count; also spend gold, earn XP, level up, and toggle tracking off/on.
4. Confirm `/reload` keeps both sessions, relog resets them, and zoning resets neither.
5. Start a new farm session: gold and item-session stats reset; XP and lifetime totals stay intact.
6. Exercise General/XP/Gold settings, long German labels, UI scale changes, frame dragging, minimap dragging, and hiding/showing windows. Check minimum/maximum sizes and fonts; verify rested and un-rested XP bar labels, bonus segment, and bonus amount.
7. Attempt options opening in combat and after combat. Check played time before and after a level-up.
8. Use BugSack/BugGrabber or `/console scriptErrors 1`; enable `/console taintLog 1` for the test and verify no new addon errors or blocked actions.

</details>