# Crew HP - Lua Port

Lightweight crew health HUD for Barotrauma, rebuilt as a Lua-only LuaCs client overlay.

## What It Does

- Shows a compact crew health panel during rounds.
- Displays current HP, downed state, and dead state at a glance.
- Highlights the controlled character.
- Supports compact, normal, and detailed display modes.
- Can sort crew by original crew order, lowest health, name, or controlled character first.
- Can show only injured crew when you want a quieter medical alert panel.
- Uses clickable in-game settings controls for scale, opacity, anchors, display mode, sorting, injured-only filtering, and row count.
- Saves scale, position, opacity, mode, sorting, filter, and row-count settings locally.

## Requirements

- Barotrauma `1.12.7.0`.
- LuaCsForBarotrauma must be enabled.
- Add LuaCsForBarotrauma as a required Workshop dependency after publishing.

## Recommended Test Setup

Enable only:

- Vanilla core package.
- LuaCsForBarotrauma.
- Crew HP - Lua Port.

Start a round and confirm the console/log contains:

- `[CrewHealthDisplay] Lua script initialized.`
- `[CrewHealthDisplay] Lua HUD loaded.`

Then confirm the HUD panel, HP bars, and `SET` settings button work without repeated `[CrewHealthDisplay] HUD update failed` console messages.

## Latest Fixes

- Version `1.0.0`: First public Lua-only release with the crew HP overlay, LuaCs autorun loading, clickable HUD settings, display modes, sorting, injured-only filtering, opacity, scale, row-count, anchor controls, visible HUD child drawing, and LuaCs-safe HUD update guards.

## Publish Notes

This port intentionally ships Lua script content only. Do not add C# source, C# plugin folders, or compiled DLLs unless a future hard blocker is documented.
