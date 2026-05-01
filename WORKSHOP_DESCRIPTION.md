[h1]Crew Vitals HUD[/h1]

[h2]Description[/h2]
Crew Vitals HUD adds a clean in-round crew health panel to Barotrauma, showing your crew's condition without opening the health interface.

The HUD is built for quick scanning during active rounds: crew names, health bars, current health text, downed state, dead state, controlled-character highlighting, and optional directional crew/player markers.

[h3]Content Added / Changed[/h3]
[list]
    [*]Added optional directional crew/player markers to help locate teammates in-game.
    [*]Added health-colored marker labels for faster crew tracking.
    [*]Added marker settings for Off, Players, or Crew.
    [*]Added marker label and nearby-marker visibility settings.
    [*]Added an in-round crew vitals HUD with HP bars and current health text.
    [*]Added Compact, Normal, and Detailed display modes.
    [*]Added sorting by crew order, lowest health, name, or your controlled character.
    [*]Added injured-only filtering for a quieter medical alert view.
    [*]Added configurable row count, opacity, scale, position, and health text style.
    [*]Added a SET panel with live-preview controls for most settings.
    [*]Added corner presets and fine X/Y position inputs.
    [*]Added local settings persistence.
[/list]

[h2]Dependencies[/h2]
[list]
    [*]Required: LuaCsForBarotrauma / Luatrauma.
    [*]Optional: None.
    [*]Load order: Enable LuaCsForBarotrauma before this mod.
[/list]

[h2]How To Use[/h2]
[list]
    [*]Enable LuaCsForBarotrauma.
    [*]Enable Crew Vitals HUD.
    [*]Start or load a round.
    [*]Use the SET button on the HUD to adjust health bars, sorting, placement, and markers.
[/list]

[h2]Latest Release[/h2]
[list]
    [*]v1.1.0 adds optional directional crew/player markers and marker settings.
    [*]v1.0.0 added the crew vitals HUD, live-preview settings panel, display modes, sorting, injured-only filtering, and saved local settings.
[/list]

[h2]Known Issues / Issue Reports[/h2]
Known issues:
[list]
    [*]Manual Fine X/Y text entry applies when pressing Done. Button-based settings preview immediately.
    [*]Large modpacks and heavily customized UI setups need more player testing.
[/list]

When reporting an issue, please include:
[list]
    [*]Enabled mod list/load order
    [*]LuaCs log or error text
    [*]Singleplayer/multiplayer and host/client role
    [*]Resolution/UI scale if the HUD placement looks wrong
    [*]Steps to reproduce
[/list]

[h2]Localization[/h2]
[list]
    [*]English: Supported.
    [*]Other languages: Not currently translated.
[/list]

[h2]Compatibility[/h2]
[list]
    [*]Known compatible: Vanilla Barotrauma with LuaCsForBarotrauma enabled.
    [*]Known conflicts: None known.
    [*]Untested: Large UI overhaul modpacks.
[/list]

[h2]Warnings / Recommendations[/h2]
[list]
    [*]Runtime: LuaCsForBarotrauma Lua script.
    [*]No C# mod enabling is required for this mod.
    [*]Recommended first test: enable only vanilla core, LuaCsForBarotrauma, and Crew Vitals HUD.
[/list]

[h2]Credits[/h2]
[list]
    [*]Lua port and release package: Crew Vitals HUD.
    [*]Testers/contributors: Player testing and issue reports are appreciated.
[/list]
