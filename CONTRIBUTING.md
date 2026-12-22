# Contributing to XPGoldTracker

Thanks for helping improve XPGoldTracker for World of Warcraft: Forever. Bug reports, feature ideas, documentation fixes, and code contributions are welcome.

## Report an issue or suggest a feature

Please search [existing issues](https://github.com/rerlache/wow-addon-xpgoldtracker/issues) first, then use the repository's **Bug report** or **Feature request** issue form. For bug reports, include the addon version, Forever client/interface version, reproduction steps, and any Lua error or stack trace. Remove character names or other private information from logs and screenshots.

## Development setup

- Target client: World of Warcraft: Forever, Interface `16001`.
- Runtime compatibility: Lua 5.1.
- No third-party libraries are bundled.

From the repository root, install or make available Lua 5.1 and Luacheck, then run:

- `lua5.1 tests/validate.lua` — checks the TOC, load order, Lua syntax, namespace, and Core/UI boundaries.
- `lua5.1 tests/run.lua` — runs the isolated regression suite.
- `luacheck Core Modules UI Locales tests` — checks Lua style and diagnostics.
- `pwsh -File tests/package.ps1` — checks stable and pre-release archives and rejects invalid tags.

The tests do not replace an in-game test in Forever. If you cannot test in game, say so in the pull request.

## Project structure

- `Core/`: namespace, constants, compatibility wrappers, persistence, events, feedback, and the optional RHToolsCore adapter.
- `Modules/XP/`, `Modules/Gold/`, `Modules/Sessions/`, `Modules/Zones/`, and `Modules/Commands/`: tracking, played-time clocks, zones, and slash commands.
- `UI/` and `Locales/`: presentation and translations. `Media/` contains runtime artwork; `Assets/` contains documentation screenshots.
- `tests/`: simulated WoW regression tests and packaging checks. `scripts/`: release preparation and packaging. `.github/`: workflows and the full guide.

Runtime load order is defined by [XPGoldTracker.toc](XPGoldTracker.toc), not by directory: locales and bootstrap/database load first, followed by zone, XP, gold and played-time modules, integration, events, feedback, commands, and UI. In particular, gold extends the XP-created tracking namespace, and events dispatch to the tracking and session modules. Core and modules own data and game events; UI receives callbacks and uses public Core mutators. The isolated tests exercise cold startup, migrations, API failures/secrets, event fallback, sessions, resets, level-ups, mob XP estimates, rested XP, loot-quality values, settings, minimap behavior, and lazy UI.

VS Code recommendations are in [.vscode/extensions.json](.vscode/extensions.json). The WoW API extension automatically resolves its installed annotation path, including version changes; do not copy another machine's extension path. Its Lua environment deliberately omits standalone file APIs; the test harness isolates those APIs explicitly. Existing personal terminal settings are not required to run tests or CI.

Build an installable archive locally with `pwsh -File scripts/Package.ps1`. It uses the manifest as an allowlist and produces an archive under `dist/` with the required top-level folder, excluding tests, CI files, and editor configuration.

## Compatibility and limitations

- Actual money and XP events are the primary data source. If registration fails, only the affected tracking path uses a one-second fallback. Polling sees **net changes** and cannot distinguish income from expenses occurring within the same interval.
- Missing, failing, non-finite, and secret API samples are not treated as zero. After a gap, tracking establishes a fresh baseline rather than inventing gains or losses. Changes during that gap cannot be recovered.
- More than one level between valid XP samples cannot be reconstructed without the intermediate thresholds. Known XP is retained, the session is marked incomplete, and its ETA is disabled.
- `PLAYER_ENTERING_WORLD` must supply `isInitialLogin` and `isReloadingUi`. If these flags are missing, tracking pauses with a message rather than guessing and discarding a session.
- Opening Blizzard options is blocked during combat. Ordinary addon statistics windows remain usable. Deferred category registration retries after combat without unexpectedly opening the panel.
- Future SavedVariables schema versions are left untouched and tracking is disabled. Supported old schemas migrate additively; counters and valid settings are preserved.
- Played time remains unavailable until a valid `TIME_PLAYED_MSG`. A level-up resets the local level clock without issuing ambiguous overlapping played-time requests.
- The approximate mob count uses the average XP of up to the last 10 recognized, named mob-kill messages; quest XP is excluded. It resets on level-up, reload, or when XP tracking is toggled. Unsupported or secret messages and kills awarding no XP are not counted. Client event and message formats must be verified in Forever; the estimate can be unavailable or incomplete.
- Item loot is counted from the client's localized self-loot messages. Optional market estimates are bounded below by vendor prices; sales are reconciled using vendor proceeds and item-count drops while a merchant is open. Items sold outside a merchant, stored/transferred, or used are not reconciled, and untracked pre-existing inventory is not assigned item value.
- Pending quality lookups are limited to 500 item types per farm session. The displayed quality breakdown is the value of remaining farm-session holdings, not lifetime totals or historical counts.

## SavedVariables data contract

The local source is `WTF/Account/<account>/SavedVariables/XPGoldTracker.lua`, containing `XPGoldTrackerDB` with account `schemaVersion = 1` and `chars` keyed by player GUID. Each value contains the fields below and SagaLog-style top-level `guid`, `name`, `firstName`, `lastName`, `realm`, `class`, `level`, `faction`, and `race`; the `character` table retains the same identity for existing snapshot consumers. WoW serializes it on logout, UI reload, or exit; it is not an online API. No network transfer or backend is implemented. Readers must parse the file as data, never execute it, and retry if WoW is writing it. Reject unknown future account or character schemas.

The legacy `XPGoldDB` remains declared per character solely for migration. On each character's first login its old data is copied into the GUID-keyed account table; the old data is not modified or merged into an existing account entry. GUID conflicts block migration and require manual review. Back up `WTF` before upgrading. No data exists in the account file for a character until that character logs in and WoW saves.

- Character `schemaVersion`: currently `10`.
- `character`: optional `guid` from `UnitGUID("player")`, `name`, `firstName`, `lastName`, `realm`, `class`, `level`, `faction`, and `race`. Tokens follow SagaLog's identity APIs; names are display data, not identifiers. Missing/secret data is omitted. Never upload a character without `guid` or with `identityConflict = true`; a conflicting GUID clears the usable GUID and requires manual review, not a name-based merge. Old characters gain a GUID only after logging in with the updated addon.
- `capturedAt`: Unix seconds when the most recent logout/reload data was finalized, absent until then. `session.endedAt` is the same save boundary, **not proof of a permanent logout**: `/reload` retains `session.startedAt` and clears `endedAt` on resumption. A later snapshot with the same `startedAt` can supersede an apparently ended session. Saved timestamps have one-second resolution and may collide; do not silently discard distinct snapshots with the same natural key.
- `played`: absent until a valid `TIME_PLAYED_MSG`. `totalSeconds` and `receivedAt` are the unadvanced response and its Unix timestamp. `levelSeconds` and `level` are present only when the response can be associated with the current level. A reply spanning a level-up retains the total but omits the ambiguous level sample.
- `totals` and `session`: existing cumulative XP, `kills`, `moneyCopper`, `moneySpentCopper`, `itemLootCount`, `itemHoldings`, `itemValueCopper`, `itemQualityValues`, and `itemHeldQualityCounts`. A holding is keyed by item ID and has `count`, `unitPrice`, optional `vendorPrice`, `quality`, and `priceKnown`; at most 500 item types are tracked. Item values are estimates for *remaining* tracked holdings, not lifetime loot or current wallet balance. Kill counts cover only recognized XP-awarding mob messages while XP tracking is enabled, not all kills. Legacy counts are retained.
- `session` also contains `startedAt`, `goldStartedAt`, `xpPausedSeconds`, `goldPausedSeconds`, optional `xpPausedAt`/`goldPausedAt`, `xpIncomplete`, `goldSessionStopped`, and `itemQualityCounts`. Login starts a new XP and gold session; `/reload` preserves both. A farm reset changes only the gold session. Server session keys must distinguish the gold start from the XP session start.
- `totals.zones` and `session.zones`: numeric map IDs from `C_Map.GetBestMapForUnit("player")`, or the string key `unknown`. A zone contains optional localized `name` and `nameLocale`, `xp`, `kills`, `moneyCopper`, `moneySpentCopper`, `itemLootCount`, `itemValueCopper`, and `seconds`. Missing counters in an existing zone mean zero. `seconds` is online wall time, including disabled tracking and stopped farm sessions; it excludes offline/reload gaps and is settled on zone changes and save boundaries. It is not an active-XP denominator. `session.zones[*].goldSeconds` counts only time with gold tracking enabled and the farm session running, and resets with that farm session. Do not claim accurate per-zone XP/hour excluding disabled XP time from these fields.
- Zone `itemHoldings` maps item IDs to counts attributed to that loot zone. Revaluation and merchant sales update `itemValueCopper` by origin, so zone item values sum to the corresponding remaining-holdings value. Unavailable map IDs, old pre-zone counters/holdings, overflow beyond 500 map IDs, or overflow beyond 5,000 non-unknown zone/item pairs per section use `unknown`; an in-game warning reports limits. Untracked old zone time cannot be recovered. The existing loot and sale reconciliation limitations still apply.
- Counts, durations, copper amounts, and timestamps are nonnegative integers bounded by `2^53 - 1`; monetary values use copper. Timestamps are Unix seconds from the client clock, not a guaranteed server clock. Localized zone names are display data, not keys. The reader must convert mixed numeric/string Lua keys to JSON object keys explicitly.
- Synchronize only character identity and statistics. `settings`, `framePositions`, and local tracking internals are not part of the upload contract. Rates are derived externally; existing quality and item-value totals are maintained by the addon.

The optional export-only RHToolsCore adapter produces a separate versioned snapshot format documented in the [full guide](.github/README.md#optional-rhtoolscore-export). On first export it adds `exportIdentity` to the current character's `XPGoldTrackerDB.chars[guid]` record to persist a source identifier and separate XP/gold session sequence numbers. No migration to `RHToolsDB` occurs, and imports are always rejected. The inspected RHToolsCore 1.0.0 source still has a Lua 5.1 syntax error in `Validation.lua`, and `SafeCall` drops additional adapter return values, including rejection reasons.

Server-side snapshot history begins with uploads; neither earlier sessions nor zone transitions can be reconstructed from a single SavedVariables file. Zone wall time and the gold-only active clock intentionally do not provide separate active XP time.

## Before opening a pull request

1. For a larger change, open or comment on an issue first so the proposed behavior can be discussed.
2. Create a focused branch from `main` and keep the change scoped.
3. Keep Core and UI separated: Core owns game events and data; UI uses callbacks and public Core APIs.
4. Add or update both `Locales/enUS.lua` and `Locales/deDE.lua` for user-facing text.
5. Update the TOC load order when adding, deleting, or renaming Lua/XML files. Never edit bundled third-party libraries under `Libs/`.
6. Add an additive SavedVariables migration when persisted data changes; do not discard existing player data.
7. Check potentially secret values before arithmetic, comparisons, formatting, or string processing. Do not call protected spell/item actions directly from click handlers.
8. Run the validation, test, and lint commands above. Include in-game test notes, results, and screenshots when relevant.
9. Use the repository's [pull request template](.github/pull_request_template.md) and link the related issue.
10. Document user-facing changes in both READMEs: [.github/README.md](.github/README.md) is the full guide with screenshots shown on GitHub; the root `README.md` is a short, image-free summary shipped in the addon archive. Keep commands and installation steps consistent between them.

## Release notes

Normal changes are summarized under the next version in `CHANGELOG.md`. Releases are made from an annotated stable `vMAJOR.MINOR.PATCH` tag that matches the TOC version and top changelog entry. Do not push a release tag unless the Forever in-game smoke test has been completed and the repository's CurseForge `CF_API_TOKEN` secret is configured.

The release workflow rejects lightweight tags and unsupported tag formats, extracts the matching changelog notes, and runs all tests before publishing to GitHub and CurseForge for World of Warcraft: Forever. Set `X-Curse-Project-ID` in the TOC; the CurseForge project must exist and be approved. The ordinary validation workflow runs on branch pushes, pull requests, and manual dispatch—not tag pushes—so release checks are not duplicated.

### Pre-releases

Annotated `vMAJOR.MINOR.PATCH-alpha`, `-beta`, or `-rc` tags (optionally numbered, for example `v2.0.0-rc.2`) run the same validation and tests but only create a GitHub pre-release with the `XPGoldTracker-<version>-<suffix>.zip` archive. They never upload to CurseForge and do not require `CF_API_TOKEN`. The base version must still match the source TOC `## Version` (which stays `MAJOR.MINOR.PATCH`) and the top changelog entry. Only the TOC inside the pre-release archive contains the full version suffix. To build that archive locally, use `pwsh -File scripts/Package.ps1 -PrereleaseTag v2.0.0-alpha.1`, replacing the tag with one matching the source TOC.

After a stable `vMAJOR.MINOR.PATCH` release has been published successfully, the workflow deletes that version's pre-releases and their tags (for example `v2.0.0-alpha.1` and `v2.0.0-rc.2` when `v2.0.0` is released). Other versions are untouched. Cleanup problems only produce warnings and never fail the release; run `git fetch --prune --prune-tags` to remove the deleted tags locally.

```powershell
git tag -a v2.0.0-alpha.1 -m "2.0.0 alpha 1"
git push origin v2.0.0-alpha.1
```

### Required Forever smoke test before release

1. Back up existing character SavedVariables. Test both a fresh character database and a migrated one.
2. Verify login/reload flags with EventTrace; `/xgt debug` logs world-entry arguments.
3. Loot single and stacked items, verify delayed vendor prices, sell tracked items to a merchant, and check that actual cash plus remaining item value does not double-count; also spend gold, earn XP, level up, and toggle tracking off/on.
4. Confirm `/reload` keeps both sessions, relog resets them, and zoning resets neither.
5. Start a new farm session: gold and item-session stats reset; XP and lifetime totals stay intact.
6. Exercise General/XP/Gold settings, long German labels, UI scale changes, frame dragging, minimap dragging, and hiding/showing windows. Check minimum/maximum sizes and fonts; verify rested and un-rested XP bar labels, bonus segment, and bonus amount.
7. Attempt options opening in combat and after combat. Check played time before and after a level-up.
8. Use BugSack/BugGrabber or `/console scriptErrors 1`; enable `/console taintLog 1` for the test and verify no new addon errors or blocked actions.
