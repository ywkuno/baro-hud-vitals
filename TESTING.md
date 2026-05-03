# Testing Crew Vitals HUD

## Baseline Smoke Test

1. Disable all non-core mods.
2. Enable LuaCsForBarotrauma.
3. Enable local mod `Crew Vitals HUD`.
4. Do not enable LuaCs C# mods; this port should not need them.
5. Start a round.
6. Confirm the log contains `[CrewHealthDisplay] Lua script initialized.`
7. Confirm the log contains `[CrewHealthDisplay] Lua HUD loaded.`
8. Confirm the HUD panel appears, HP bars update, and the `SET` button opens settings.
9. Confirm crew markers appear near crew members when `Markers` is set to `Crew`.
10. Confirm the console does not repeat `[CrewHealthDisplay] HUD update failed` or `[CrewHealthDisplay] HUD update disabled after error`.
11. If no `[CrewHealthDisplay]` log appears, confirm `Lua/Autorun/init.lua` is listed in `filelist.xml` and LuaCsForBarotrauma is enabled.

## Feature Checks

- Click the `Mode` buttons through `Compact`, `Normal`, and `Detail`; confirm the HUD layout changes immediately.
- Click the `Sort` buttons through `Crew`, `Lowest`, `Name`, and `You`; confirm crew ordering changes immediately.
- Toggle `Injured` on; damage a crew member and confirm healthy crew are hidden immediately.
- Use `Rows` `+` and `-` between `3` and `24`; confirm the list clamps to that range.
- Click `Top Left`, `Top Right`, `Bot Left`, and `Bot Right`; confirm placement moves to the expected corner immediately.
- Use `Opacity` `+` and `-`; confirm the panel background changes without hiding text.
- Use `Scale` `+` and `-`; confirm the HUD grows and shrinks without overlapping the `SET` button.
- Click `Markers` through `Off`, `Players`, and `Crew`; confirm markers hide/show immediately.
- Click `Marker Labels` through `Off` and `Name`; confirm marker labels hide/show immediately.
- Click `Color Mode` through `Health` and `Job`; confirm the HUD bars/text and crew markers switch between condition colors and job-themed colors.
- Use `Marker Size` `+` and `-`; confirm marker arrows resize immediately without breaking labels.
- Toggle `Nearby`; confirm nearby crew markers hide/show according to the setting.
- Move around or pan away from crew; confirm marker arrows rotate toward your controlled character.

## Useful References

- Barotrauma console commands: https://barotraumagame.com/wiki/Console_Commands
- Official Barotrauma mod documentation: https://regalis11.github.io/BaroModDoc/
- LuaCsForBarotrauma Lua docs: https://evilfactory.github.io/LuaCsForBarotrauma/lua-docs/
