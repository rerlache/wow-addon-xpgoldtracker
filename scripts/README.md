# Version and release scripts

Run from the repository root in PowerShell (`pwsh`):

```powershell
./scripts/update-version.ps1
```

The interactive assistant asks for a version (`v1.1.0` or `v1.1.0-alpha.1`, `-beta.2`, `-rc.3`), release notes and permission to commit only the root `.toc` and `CHANGELOG.md`. The TOC stores the base version without `v` or prerelease suffix. For stable versions it asks whether to run `release.ps1` immediately. Prereleases are prepared but **not automatically tagged**; publish one explicitly with `./scripts/release.ps1 -Version v1.1.0-beta.1`.

`release.ps1` rejects staged, unstaged and untracked changes, non-main branches, divergent/behind remote main, duplicate tags, and TOC/changelog mismatches. After confirmation it pushes a local version commit (if needed), creates an annotated tag and pushes it. Never manually edit or push a tag unless you intend to publish a release.

Tag push triggers GitHub Actions validation and release. Stable releases can upload to CurseForge only when the TOC contains a configured project ID; prereleases stay on GitHub. Existing workflow controls cleanup of superseded prereleases.

**Prerequisites:** Git, configured `origin`, Git credentials and PowerShell. Run the scripts yourself; no tests, tags or releases are executed by adding these files.
