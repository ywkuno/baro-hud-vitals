# Changelog

## 1.0.0 - Initial Lua-Only Release

### Added

- Added the Lua-only LuaCs client HUD overlay for crew health.
- Added HP bars, current HP text, downed state, dead state, and controlled-character highlighting.
- Added compact, normal, and detailed HUD display modes.
- Added sorting options for crew order, lowest health, name, and controlled character first.
- Added injured-only filtering for a quieter medical alert view.
- Added configurable max visible rows, panel opacity, HUD scale, and screen position.
- Added clickable `SET` menu controls with buttons, toggles, cycle controls, `+`/`-` steppers, and one-click corner anchors.
- Added a LuaCs `Lua/Autorun/init.lua` entrypoint so the client HUD script loads when the mod is enabled.
- Added local settings persistence via `CrewHealthDisplayLua.json`.
- Added publishable release files: `VERSION.txt`, `WORKSHOP_DESCRIPTION.md`, `TESTING.md`, and this changelog.
- Added LuaCs-safe guards around optional Barotrauma HUD/menu state checks to avoid repeated console spam on runtimes where those GUI members are unavailable.
- Fixed the HUD draw update call so child elements such as names, HP bars, and the `SET` button are included.

### Notes

- This release is treated as the first public Workshop version, even though internal staging used higher temporary version numbers.
- This remains a Lua-only LuaCs mod package.
- The remaining required verification is an in-game smoke test with only vanilla core, LuaCsForBarotrauma, and this local mod enabled.
