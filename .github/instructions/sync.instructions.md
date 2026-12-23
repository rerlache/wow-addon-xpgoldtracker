---
applyTo: "**/*Sync*.lua,Modules/Commands/SlashCommands.lua,UI/Settings.lua"
---

# Sync and data safety

- RHWoWSync is optional; tracking works without it.
- Preserve existing device-to-server snapshot/export format and character GUIDs.
- Store the Connection ID using existing XPGoldTrackerDB fields; never confuse it with account identity or credentials.
- Use `/xgtsync` without conflicting shared slash-command registrations.
- Share connection management between Settings and slash commands.
- Never erase XP, gold, session or character data when disconnecting or resetting.
- Test persistence, UUID validation and compatibility when changing sync behavior.
