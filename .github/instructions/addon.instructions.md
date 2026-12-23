---
applyTo: "**/*.lua,**/*.toc"
---

# Addon conventions

- Target WoW: Forever (Interface 16001), Lua 5.1.
- Respect combat lockdown and supported WoW APIs.
- Preserve Core/Modules/UI/Locales organization and `.toc` load order.
- Keep XP, gold, zone and session tracking accurate; avoid unnecessary work in frequent events.
- Preserve SavedVariables schemas, character identity and historical tracking data.
- Localize user-facing text in enUS/deDE and avoid unnecessary globals.
