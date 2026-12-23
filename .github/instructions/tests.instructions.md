---
applyTo: "tests/**,scripts/**,.github/workflows/**"
---

# Tests and CI

- Keep tests deterministic and compatible with supported Lua versions.
- Cover XP/gold calculations, sessions, SavedVariables migrations and sync when affected.
- Mock WoW API globals only in test support; prefer targeted Luacheck configuration over blanket suppressions.
- Keep release workflows and packaging intact; never tag or release without a request.
- Report tests run, failures and unverified in-game behavior.
