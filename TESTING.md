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

## Feature Checks

- Set `Mode` to `compact`, `normal`, and `detailed`; confirm the HUD layout changes.
- Set `Sort` to `crew`, `lowest`, `name`, and `controlled`; confirm crew ordering changes.
- Set `Injured only` to `on`; damage a crew member and confirm healthy crew are hidden.
- Set `Rows` between `3` and `24`; confirm the list clamps to that range.
- Set `Anchor` to `TL`, `TR`, `BL`, and `BR`; confirm placement moves to the expected corner.
- Change `Opacity`; confirm the panel background changes without hiding text.

## Useful References

- Barotrauma console commands: https://barotraumagame.com/wiki/Console_Commands
- Official Barotrauma mod documentation: https://regalis11.github.io/BaroModDoc/
- LuaCsForBarotrauma Lua docs: https://evilfactory.github.io/LuaCsForBarotrauma/lua-docs/
