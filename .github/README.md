<h1 align="center">XPGoldTracker</h1>

<p align="center">Lightweight XP and gold tracking for <strong>World of Warcraft: Forever</strong>, Interface <strong>16001</strong> (Patch 1.60.1).</p>

<p align="center">
	<a href="https://github.com/rerlache/wow-addon-xpgoldtracker/releases"><img src="https://img.shields.io/github/v/release/rerlache/wow-addon-xpgoldtracker?style=flat-square&amp;color=d4af37&amp;label=release" alt="Latest release"></a>
	<a href="https://github.com/rerlache/wow-addon-xpgoldtracker/releases"><img src="https://img.shields.io/github/downloads/rerlache/wow-addon-xpgoldtracker/total?style=flat-square&amp;color=2ea44f&amp;label=downloads" alt="Total downloads"></a>
	<a href="https://github.com/rerlache/wow-addon-xpgoldtracker/actions/workflows/validate.yml"><img src="https://img.shields.io/github/actions/workflow/status/rerlache/wow-addon-xpgoldtracker/validate.yml?branch=main&amp;style=flat-square&amp;label=build" alt="Validation workflow status"></a>
	<img src="https://img.shields.io/badge/interface-16001-blue?style=flat-square" alt="WoW interface 16001">
	<a href="../LICENSE"><img src="https://img.shields.io/badge/license-MIT-d4af37?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
	<a href="#xpgoldtracker">README</a> ·
	<a href="https://github.com/rerlache/wow-addon-xpgoldtracker/blob/main/CONTRIBUTING.md">Contributing</a> ·
	<a href="../LICENSE">License</a>
</p>

Forever uses a modern Retail/Midnight-based engine, not Classic Era. This addon does not claim support for other clients.

## Features

- Separate draggable XP and gold windows, created only when needed.
- XP progress with hourly rate, rested-bonus overlay, session duration, remaining XP, estimated time, and approximate mob kills to the next level.
- Gold cash income and expenses, hourly rate, and vendor or optional Auctionator/TradeSkillMaster estimates for unsold tracked loot, with session and lifetime totals.
- GoldFrame with separate farm and lifetime sections, remaining item counts and values by quality, and a right-click menu for display and pricing options.
- Total played time and time at the current level when supplied by the client.
- Blizzard **Options → AddOns** integration with General, XP, and Gold pages.
- A separate settings window opened from the minimap, GoldFrame, or slash commands without opening the game menu when closed.
- Draggable minimap button outside the rim: left-click toggles both windows; right-click toggles settings.
- Per-character settings, counters, positions, and English/German localization.
- Per-character identity, zone statistics, and the latest played-time response saved locally.
- Optional export-only RHToolsCore adapter for character, session, and lifetime snapshots; no network upload or import is implemented.

Lifetime XP is retained in saved data. Historical session logs and additional lifetime XP views are not implemented. Kill counters include only recognized XP-awarding mob messages while XP tracking is enabled; they are not used in the mob estimate.

Zone statistics start when this version is installed. Older counters and remaining item values are attributed to an unknown zone, not reconstructed. Zone time is online wall time, including time while tracking is paused; the separate farm-session zone clock excludes stopped or disabled gold tracking. Item values follow the zone where the remaining items were looted, including later revaluations and merchant sales. Missing zone IDs and entries over the tracking limits are recorded under unknown.

WoW writes account SavedVariables on logout, `/reload`, or exit, so an external reader cannot see live in-memory changes. Data is stored in `WTF/Account/<account>/SavedVariables/XPGoldTracker.lua` under `XPGoldTrackerDB.chars[guid]`. The saved played-time sample is not advanced after its server response. If the GUID is unavailable, tracking pauses and retries; a conflicting saved identity blocks loading until reviewed. Back up SavedVariables before resolving a mismatch. The data format and limitations are documented in the [contributing guide](../CONTRIBUTING.md#savedvariables-data-contract). Sync tools must support the new account-wide format.

## Optional RHToolsCore export

The adapter registers when a compatible RHToolsCore is available; XPGoldTracker also works without it. It exposes snapshots only: both import methods reject data, and neither addon nor adapter uploads anything. A separate sync client/server must transport and store the data. The inspected RHToolsCore 1.0.0 source still has a Lua 5.1 syntax error in `Validation.lua` and drops adapter error details; its maintainer needs to fix these issues.

Adapter schema version `1` is independent of SavedVariables schema version `10`. The following illustrates the Lua table returned by `ExportData()` (optional fields may be absent):

```lua
{
  schemaVersion = 1, databaseSchemaVersion = 10, exportedAt = 10005,
  source = "10000-123456789-234567890-345678901",
  character = { guid = "Player-1-00000001", name = "Example", realm = "Forever", level = 10 },
  currentXP = { value = 950, maximum = 1000 },
  played = { totalSeconds = 500, levelSeconds = 60, level = 10, receivedAt = 10000 },
  lifetime = { xp = 50, kills = 0, moneyCopper = 250, moneySpentCopper = 0,
    itemLootCount = 0, itemValueCopper = 0 },
  session = {
    xp = { id = "<source>:1", startedAt = 10000, elapsedSeconds = 5, gained = 50,
      thisLevel = 50, startingLevel = 10, kills = 0, incomplete = false },
    gold = { id = "<source>:2", startedAt = 10000, elapsedSeconds = 5,
      moneyCopper = 250, moneySpentCopper = 0, itemLootCount = 0, itemValueCopper = 0, stopped = false },
    -- endedAt is present only at a save boundary.
  },
}
```

Amounts are nonnegative integers; money is in copper, timestamps are client-clock Unix seconds, and elapsed times exclude disabled/paused tracking. `itemValueCopper` is the current estimated value of remaining holdings, not cash income, and can decrease. `currentXP` and `played` are samples, not accumulated gains. Optional character fields are `firstName`, `lastName`, `class`, `faction`, and `race`; unavailable values are omitted. An unavailable or conflicting character GUID blocks export.

Lifetime and session values are **cumulative snapshots, not deltas**; never add successive snapshots or session totals to lifetime totals. `exportIdentity` in `XPGoldTrackerDB.chars[guid]` gives XP and gold sessions separate stable IDs across reloads; a login changes both, while a farm reset changes only the gold ID, even within the same second. IDs are initialized on first export; historical sessions are not reconstructed. Resets by older addon versions are detected from their start times, except when those collide within the same second. `source` is a randomly generated local identifier, not a security credential or guaranteed globally unique ID.

Server conflict policy: scope records by character GUID, source, and session ID; treat exact repeats as no-ops, and store different snapshots as separate observations rather than summing them. Do not silently overwrite same-timestamp differences or assume client timestamps order snapshots: clocks and copied SavedVariables can produce conflicts, including divergent snapshots with the same IDs. Flag such conflicts for review. Keep lifetime observations per source rather than adding or automatically merging overlapping histories. The local `XPGoldDB`, active session, settings, and lifetime totals are never replaced by the adapter.

## Screenshots

### In-game windows

<table>
	<tr>
		<th>XP frame</th>
		<th>Gold and XP frames</th>
	</tr>
	<tr>
		<td><a href="../Assets/XPGoldTracker-XPBar.png"><img src="../Assets/XPGoldTracker-XPBar.png" alt="XP frame showing level progress, played time, and mob estimate" width="100%"></a></td>
		<td><a href="../Assets/XPGoldTracker-GoldFarmInfo.png"><img src="../Assets/XPGoldTracker-GoldFarmInfo.png" alt="Gold frame and XP frame displayed in game" width="100%"></a></td>
	</tr>
</table>

### Settings

<table>
	<tr>
		<th>General</th>
		<th>XP frame</th>
	</tr>
	<tr>
		<td><a href="../Assets/XPGoldTracker-OptionsGeneral.png"><img src="../Assets/XPGoldTracker-OptionsGeneral.png" alt="General addon settings" width="100%"></a></td>
		<td><a href="../Assets/XPGoldTracker-OptionsXP.png"><img src="../Assets/XPGoldTracker-OptionsXP.png" alt="XP frame settings" width="100%"></a></td>
	</tr>
	<tr>
		<th colspan="2">Gold frame</th>
	</tr>
	<tr>
		<td colspan="2"><a href="../Assets/XPGoldTracker-OptionsGold.png"><img src="../Assets/XPGoldTracker-OptionsGold.png" alt="Gold frame settings" width="70%"></a></td>
	</tr>
</table>

### Minimap and context menu

<table>
	<tr>
		<th>Minimap button and tooltip</th>
		<th>Transparent window and right-click menu</th>
	</tr>
	<tr>
		<td><a href="../Assets/XPGoldTracker-MinimapIcon.png"><img src="../Assets/XPGoldTracker-MinimapIcon.png" alt="Minimap button with its interaction tooltip" width="100%"></a></td>
		<td><a href="../Assets/XPGoldTracker-Transparent-Context.png"><img src="../Assets/XPGoldTracker-Transparent-Context.png" alt="Transparent addon windows and the farm-session context menu" width="100%"></a></td>
	</tr>
</table>

## Installation

Extract the release archive into the Forever client's `Interface/AddOns` directory. The resulting addon folder must be named **XPGoldTracker**, containing [XPGoldTracker.toc](../XPGoldTracker.toc) directly inside it. The GitHub repository name `wow-addon-xpgoldtracker` is not the installation folder name.

### Upgrading from per-character XPGoldTracker data

Exit WoW and back up the `WTF` folder before updating. Log in once with each character and log out or `/reload` to copy its old `XPGoldDB` into the account-wide file. The old per-character file is retained as a backup; the account entry takes precedence if it already exists and is never automatically merged. A conflicting GUID stops migration and requires manual review. Characters not yet logged in remain only in their old files.

### Upgrading from XPGoldGained

WoW associates per-character SavedVariables **files** with the addon folder name. The Lua variable remains `XPGoldDB`, but renaming the addon does **not** make WoW automatically load the old addon's file.

1. Exit WoW completely, then back up the existing `WTF` folder. Do not copy saved data while the client is running.
2. For each character, find the old file at `<Forever client>/WTF/Account/<account>/<realm>/<character>/SavedVariables/XPGoldGained.lua`.
3. If `XPGoldTracker.lua` does **not** already exist in that same directory, **copy** `XPGoldGained.lua` to `XPGoldTracker.lua`. Leave the old file intact as a backup. Do not edit the `XPGoldDB` variable inside it. If the new file already exists, do not overwrite or merge it automatically; back up both files and decide which data to keep first.
4. Install the new `XPGoldTracker` folder and remove or disable the old `XPGoldGained` addon to avoid duplicate tracking and slash-command conflicts. Do not delete the old SavedVariables file.
5. Start WoW and check each migrated character's lifetime totals, settings, and frame positions. Each login also copies that character into the account-wide file as described above. A login starts a new session as described below.

Fresh installations need no migration. Until the file is copied, the new addon starts with fresh character data; it cannot read the old addon's SavedVariables file by itself.

Completely restart the client after updating the manifest or file layout. For Lua-only development changes, `/reload` is sufficient. Confirm the client interface with `/dump select(4, GetBuildInfo())`; do not replace Forever's `16001` with a Retail interface number.

## Sessions and resets

| Action | XP session | Gold farm session | Lifetime totals/settings/positions |
|---|---|---|---|
| `/reload` | Kept | Kept | Kept |
| Relog / new login | New session | New session | Kept |
| Zone change | Kept | Kept | Kept |
| **New farm session** / `/xgt reset` | Kept | Reset cash, item loot count/value, expenses, and start time | Kept |

Session duration uses wall-clock time, including loading/reload time. Each hourly rate excludes time and gains while its tracking module is disabled; enabling it does not backfill them. Resetting the farm session first settles any outstanding gold sample into lifetime totals. Poor, bound, bind-on-pickup and quest items use vendor prices. Other items use the lowest available selected market price, never below vendor value. Vendor sales replace the tracked estimate with actual cash.

The GoldFrame menu can stop and resume the farm session independently of lifetime tracking. While stopped, new cash and loot count only toward lifetime totals and session time is paused. Selling previously tracked session items still reduces their session quantity and value, while the proceeds count only toward lifetime cash. The stopped state survives `/reload`; a new login starts a new session. Clearing a stopped session leaves it stopped. The gold tracking module must be enabled to resume.

The farm-session total is cash income plus the estimated value of remaining tracked loot minus expenses; both it and Gold / Hour can be negative. The lifetime total is cash income minus expenses and does not include estimated item values.

The Gold settings page lets you enable each pricing addon independently. An installed addon is enabled by default; a missing addon has a disabled checkbox. In either Gold settings or the GoldFrame's right-click menu, open **Item Prices**, then an item quality to select one or more pricing sources; vendor price is always active. TSM's default is `DBRegionMarketAvg`; `Destroy` is its combined disenchanting, milling and prospecting value. Your selections are retained if an addon is removed and later reinstalled. A pricing API and data for the selected source must be available to supply estimates. Changing these settings revalues tracked holdings when item data is available.

Loot-quality counts and values describe remaining tracked items from the current farm session, not historical loot counts. They survive `/reload` and reset with the farm session. Older holdings are categorized when item data becomes available; unknown and quality 6 or higher values remain in the total but are not displayed as separate rows.

Click **Items** to collapse or expand the quality rows. When collapsed, the header shows the count and value of all remaining tracked items, including hidden, unknown and higher-quality items. The expanded state is saved per character.

Use **Display Info** in Gold settings or the GoldFrame's right-click menu to show or hide individual rows, including each quality. Empty section headings are hidden automatically; tracking continues unchanged. These per-character display choices survive reloads and logins. The configured window height remains the minimum height even when rows are hidden. The standalone settings window can be closed with Escape or its close button; Blizzard's AddOns settings remain available separately.

Hover over settings and their labels for a short explanation.

### Clicking through frames

Transparent frames still catch mouse clicks unless they let them pass through. Choose the behavior under **General → Frame interaction**:

| Click-through mode | Behavior |
|---|---|
| **Locked frames + modifier key** (default) | Locked frames let clicks pass through to the game world. Hold the modifier key to move them or use their right-click menu, for example to unlock them. Unlocked frames work normally. |
| **Locked frames only** | Locked frames always let clicks pass through; unlock them in the frame settings. |
| **Modifier key only** | Frames always let clicks pass through; hold the modifier key to move them or open their menu. Locking has no effect. |

The modifier key (Alt, Ctrl, or Shift) applies to both frames. Lock each frame with **Lock frame** in its settings page or in its right-click menu. By default, the XP frame starts at the top center of the screen and the Gold frame at the left center until you move them.

## Commands

| Command | Action |
|---|---|
| `/xgt` or `/xgt config` or `/xgto` | Open Blizzard options |
| `/xgt toggle` | Hide both windows if either is enabled; otherwise show both |
| `/xgt xp` or `/xgtxp` | Toggle XP window |
| `/xgt gold` or `/xgtgold` | Toggle gold window |
| `/xgt reset` or `/xgtgold reset` | Start a new gold-and-item farm session; XP and lifetime totals are kept |
| `/xgt debug` | Toggle diagnostic chat output |
| `/xgt bug` or `/xgt feature` | Open the in-game feedback form for a bug report or feature request |
| `/xgt help` or `/xgt ?` | Show help |

The previous `/xgg`, `/xggo`, `/xggxp`, and `/xgggold` commands remain available as aliases, including `/xgggold reset`.

### Reporting bugs and requesting features

Use `/xgt bug`, `/xgt feature`, or **Report bug / suggest feature** in the General settings. The form mirrors the GitHub issue templates and creates a prefilled issue link. WoW addons cannot access the internet, so copy the link with Ctrl+C (the form confirms the copy in chat and closes), open it in your browser, then review and submit the issue on GitHub. The link contains your entered text; check it for private information before sharing or submitting it, as GitHub issues are public. Bug reports always include addon and client versions, even when diagnostics are disabled. Optional diagnostics add addon and client version, locale, character level and class, and installed pricing addons; they do not automatically add your character name, but your own text may contain it. If your text would make the link longer than 4,000 characters, a notice offers a link with the title, bug-report versions, and any enabled diagnostics; paste your text in the browser.

Background transparency is separate from text visibility: **100% means a fully transparent background**, not invisible text. Window height is increased when needed to prevent the selected font size from overlapping rows.

The XP and Gold settings each offer an independent choice of WoW fonts. The default preserves the client's usual font; some alternative fonts may not contain every character.

## Limitations

- The mob count is an estimate based on up to the last 10 recognized mob-kill XP messages; it can be unavailable or incomplete.
- Item prices are estimates; optional market data may be unavailable or stale. Holdings aggregate by item ID, so bound and unbound copies of the same item share a conservative valuation. Items used, transferred, or sold outside a merchant are not reconciled.
- Blizzard options cannot be opened during combat. Played time is unavailable until the client supplies it.

See the [contributing guide](https://github.com/rerlache/wow-addon-xpgoldtracker/blob/main/CONTRIBUTING.md) for technical limitations, development, and verification details.

## License

XPGoldTracker is distributed under the [MIT License](../LICENSE).