# Changelog

## 2.2.0 - Clickable Settings QoL

### Added

- Replaced typed mode, sort, injured-only, rows, scale, opacity, and anchor controls with clickable in-game buttons.
- Added `+` and `-` controls for scale, opacity, and max visible rows.
- Added cycle buttons for HUD mode and crew sorting.
- Added a one-click injured-only toggle.
- Added one-click corner anchors for top-left, top-right, bottom-left, and bottom-right placement.

### Improved

- The `SET` menu now behaves more like a proper in-game overlay instead of a config editor.
- X/Y text boxes remain available for precise normalized positioning.
- Bumped the Barotrauma content package mod version to `2.2.0`.

## 2.1.0 - Crew Health HUD Controls

### Added

- Added compact, normal, and detailed HUD display modes.
- Added sorting options for crew order, lowest health, name, and controlled character first.
- Added injured-only filtering for a quieter medical alert view.
- Added configurable max visible rows.
- Added configurable panel opacity.
- Added quick anchor presets for top-left, top-right, bottom-left, and bottom-right placement.
- Added version logging for easier smoke-test confirmation.

### Improved

- Expanded the settings panel so the new display controls can be configured in-game.
- Persisted all new display, sorting, filtering, row-count, opacity, and anchor-related settings in the Lua config file.
- Bumped the Barotrauma content package mod version to `2.1.0`.

### Notes

- This remains a Lua-only LuaCs mod package.
- The remaining required verification is an in-game smoke test with only vanilla core, LuaCsForBarotrauma, and this local mod enabled.

## 2.0.0 - Lua-Only Port Baseline

### Added

- Ported the Crew HP HUD overlay into a Lua-only LuaCs client script.
- Added the publishable `filelist.xml`, preview image, and text stubs.
- Removed the need for C# plugin/source content in the shipped local mod folder.
