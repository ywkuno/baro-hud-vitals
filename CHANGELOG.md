# Changelog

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
