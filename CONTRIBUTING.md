# Contributing to XPGoldTracker

Thanks for helping improve XPGoldTracker for World of Warcraft: Forever. Bug reports, feature ideas, documentation fixes, and code contributions are welcome.

## Report an issue or suggest a feature

Please search [existing issues](https://github.com/rerlache/wow-addon-xpgoldtracker/issues) first, then use the repository's **Bug report** or **Feature request** issue form. For bug reports, include the addon version, Forever client/interface version, reproduction steps, and any Lua error or stack trace. Remove character names or other private information from logs and screenshots.

## Development setup

- Target client: World of Warcraft: Forever, Interface `16001`.
- Runtime compatibility: Lua 5.1.
- No third-party libraries are bundled.

From the repository root, install or make available Lua 5.1 and Luacheck, then run:

- `lua5.1 spec/validate.lua` — checks the TOC, load order, Lua syntax, namespace, and Core/UI boundaries.
- `lua5.1 spec/run.lua` — runs the isolated regression suite.
- `luacheck Core UI Locales spec` — checks Lua style and diagnostics.

The tests do not replace an in-game test in Forever. If you cannot test in game, say so in the pull request.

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

## Release notes

Normal changes are summarized under the next version in `CHANGELOG.md`. Releases are made from an annotated stable `vMAJOR.MINOR.PATCH` tag that matches the TOC version and top changelog entry. Do not push a release tag unless the Forever in-game smoke test has been completed and the repository's CurseForge `CF_API_TOKEN` secret is configured.
