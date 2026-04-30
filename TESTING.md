# Testing Crew HP - Lua Port

## Baseline Smoke Test

1. Disable all non-core mods.
2. Enable LuaCsForBarotrauma.
3. Enable local mod `Crew HP - Lua Port`.
4. Do not enable LuaCs C# mods; this port should not need them.
5. Start a round.
6. Confirm the log contains `[CrewHealthDisplay] Lua script initialized.`
7. Confirm the log contains `[CrewHealthDisplay] Lua HUD loaded.`
8. Confirm the HUD panel appears, HP bars update, and the `SET` button opens settings.
9. Confirm the console does not repeat `[CrewHealthDisplay] HUD update failed` or `[CrewHealthDisplay] HUD update disabled after error`.
10. If no `[CrewHealthDisplay]` log appears, confirm `Lua/Autorun/init.lua` is listed in `filelist.xml` and LuaCsForBarotrauma is enabled.

## Feature Checks

- Click the `Mode` button through `compact`, `normal`, and `detailed`; confirm the HUD layout changes after Apply.
- Click the `Sort` button through `crew`, `lowest`, `name`, and `controlled`; confirm crew ordering changes after Apply.
- Toggle `Injured` on; damage a crew member and confirm healthy crew are hidden after Apply.
- Use `Rows` `+` and `-` between `3` and `24`; confirm the list clamps to that range.
- Click `TL`, `TR`, `BL`, and `BR`; confirm placement moves to the expected corner after Apply.
- Use `Opacity` `+` and `-`; confirm the panel background changes without hiding text.
- Use `Scale` `+` and `-`; confirm the HUD grows and shrinks without overlapping the `SET` button.

## Useful References

- Barotrauma console commands: https://barotraumagame.com/wiki/Console_Commands
- Official Barotrauma mod documentation: https://regalis11.github.io/BaroModDoc/
- LuaCsForBarotrauma Lua docs: https://evilfactory.github.io/LuaCsForBarotrauma/lua-docs/
