---
applyTo: "README.md,.github/README.md,.pkgmeta,.github/workflows/**,scripts/**,*.toc"
---
# Documentation and distribution rules

- Maintain two documentation levels:
  1. **Root `README.md`** is a concise, player-facing quick guide and **must be included in the distributed addon ZIP** with the `.toc` and Lua files.
  2. **`.github/README.md`** is the detailed GitHub/project README for extended explanations, architecture, development details, examples and troubleshooting. It must **not** be included in the addon ZIP.
- The packaged README covers: purpose, installation, first steps, main commands, optional web synchronization and concise troubleshooting/support links. Keep it readable, not a developer manual.
- Document XP, gold, session and zone tracking accurately. Never invent supported statistics or commands; inspect the actual implementation first.
- When user-facing behavior changes, update both README levels as relevant without duplicating the entire detailed README in the ZIP.
- Inspect release workflows, `.pkgmeta`, scripts and packaging exclusions. Verify that the root README is included in the release ZIP and `.github/` is excluded; do not assume this is already configured.
- Preserve existing ZIP structure, SavedVariables, release logic and dependencies.
- Do not create PRs, branches or releases. The developer handles tests; provide a manual ZIP-content checklist instead of running test suites.
- This instruction establishes a policy; do not rewrite README files or change packaging during unrelated work.
