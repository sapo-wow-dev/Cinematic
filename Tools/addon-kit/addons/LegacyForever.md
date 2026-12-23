# Legacy Forever (LegacyForever)

Version read: v2.5.37 (latest release 2026-12-16, github cjber/legacy-forever), `_forever_` only (interface 16001), 2026-12-23 (code read, not yet proven by a run).

## What it is for

Shows which unfinished "Legacy" challenges (achievement-like) you can advance in the zone, on the world map, and lists tracked ones in the objective tracker.

- World map layer: area shading, outlines, entrances (`showAreas`, `showOutlines`, `showEntrances`; Core/Saved.lua:49-55). Not a tracker part.
- Tracker section "Legacy": tracked challenges as blocks with up to 5 steps (UI/Tracker.lua). `showTracker` (default true).

## How a player starts it

- `/lf` or `/legacyforever` (Core/Core.lua:122), the map button menu (UI/Map.lua:331), the AddOn compartment.
- Tracking: tick a challenge in the map menu (`LegacyForever.API.SetTracked`, Core/API.lua:280; `Tracker.SetTracked`, UI/Tracker.lua:81).

## The tracker section: the key finding

- It is NOT a section of Blizzard's ObjectiveTrackerFrame. It is made from `ObjectiveTrackerModuleTemplate` (UI/Tracker.lua:250) but handed to ForeverCore's TrackerHost (Libs/ForeverCore/UI/TrackerHost.lua:2508 `Attach`), which `SetParent`s it to its own column: the named frame **ForeverTrackerCompanion** (TrackerHost.lua:2830, parent UIParent).
- That column is in the embedded library (Libs/ is skipped by the scan, so section 2 of the scan shows 0 named frames). ShortestPathForever embeds the same core: its sections join the same column.
- The column places itself under (or beside) the quest tracker by screen coordinates, no anchor: the game's ObjectiveTrackerFrame, Questie's list, EllesmereUI's `EUI_CustomQuestTracker`, FlareUI's `FlareUI_ObjectiveTracker` (CUSTOM_TRACKERS, :1364). It samples the tracker's rect every 0.25 s in short bursts (TrackerHost.lua:2611).
- It reads `ObjectiveTrackerFrame:IsShown()` and effective scale: a scale under 0.05 counts as "parked" (FlareUI parks at 0.001).
- It never calls SetAlpha on the column; it has its own backdrop, scrollbars, drag/lock.
- Nothing is laid out in combat (items are protected); attach waits for PLAYER_REGEN_ENABLED.

## Needs before it shows

- At least one tracked challenge (saved table `tracked` in LegacyForeverDB) and `showTracker` true.
- A character of the Legacy ruleset (Forever); a challenge the game no longer lists is skipped.

## How a test sets it up

- `LegacyForever.API.Targets()` lists the unfinished targets of the zone you stand in (keys like "627:502"); `LegacyForever.API.SetTracked(key, true)` tracks one (proven qf79c, Dun Morogh). Ironforge has no targets: the recipe asks to stand in a zone that has some. Keep the world map closed (an open map adds WorldMapFrame to the kit's diff).
- Its map parts (completion button, badge, shading) are children of WorldMapFrame: left alone (qf79c: 4 NOT COVERED with the map open).
- Proven qf79c: the row `legacyTracker` hides, stays hidden and comes back (6 pass).

## Surprises

- Dragging the column gives it a free position (`settings.x/y`): it then follows nothing.
- Hides itself when `showTracker` is off.
