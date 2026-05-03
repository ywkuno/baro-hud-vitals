# Crew Vitals HUD

Crew Vitals HUD is a LuaCsForBarotrauma mod that adds a clean in-round crew health panel to Barotrauma. It is built for quick co-op awareness: crew names, HP bars, current health text, downed/dead states, configurable sorting, and optional teammate markers.

The mod is Lua-first and does not require enabling C# mods in LuaCs settings.

## Features

- In-round crew vitals HUD with HP bars and current health text.
- Compact, Normal, and Detailed display modes.
- Sorting by crew order, lowest health, name, or controlled character.
- Injured-only filtering for a quieter medical alert view.
- Configurable row count, opacity, scale, position, health text style, color mode, and marker size.
- Optional directional crew/player markers for easier teammate tracking.
- Unified Health or Job color modes for both the HUD and markers.
- SET panel with live-preview controls for most settings.
- Local settings persistence.

## Requirements

- Barotrauma
- LuaCsForBarotrauma / Luatrauma

Load order: enable LuaCsForBarotrauma before Crew Vitals HUD.

## Install For Local Testing

Copy this mod folder to:

```text
S:\SteamLibrary\steamapps\common\Barotrauma\LocalMods\Crew HP - Lua Port
```

Then enable LuaCsForBarotrauma and Crew Vitals HUD in Barotrauma's mod list.

For fast LuaCs client reloads while testing:

```text
cl_reloadlua
```

## Package Shape

```text
filelist.xml
Lua/Autorun/init.lua
Lua/Client/CrewHealthDisplay.lua
Content/UI/crew_marker_arrow.png
Texts/*.xml
```

The source `filelist.xml` intentionally does not include Workshop-owned metadata such as `steamworkshopid`, `expectedhash`, or `installtime`.

After first Workshop upload, preserve the `steamworkshopid` in the LocalMods copy when syncing updates.

The public repo intentionally excludes local Workshop media such as the thumbnail `image.png` and marker editing scratch files. The active runtime marker asset, `Content/UI/crew_marker_arrow.png`, is included because the mod loads it in game.

## Release Files

- `VERSION.txt`: current public version.
- `CHANGELOG.md`: Steam-friendly version history.
- `STEAM_UPDATE_CHANGELOG.md`: paste-ready changelog for the Steam update field.
- `WORKSHOP_DESCRIPTION.md`: paste-ready main Workshop description.
- `TESTING.md`: smoke test and feature test checklist.

## Current Version

`1.1.0` - Crew marker update with marker settings, marker size tuning, and unified Health/Job color modes.

## License

No public license has been selected yet. Until a license is added, all rights are reserved by the repository owner.
