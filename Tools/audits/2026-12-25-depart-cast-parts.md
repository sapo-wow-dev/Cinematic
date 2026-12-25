# Teleport Vision shows with Cameras left out (fix card)
Fix: your Hearthstone and teleport casts were noted by the cameras' code alone; with Cameras not loaded, Teleport Vision never showed (B162).
Found by: release review v2.1.74
Code: Atmosphere/DepartCast.lua (new: the spells, the cast's watcher, ns.departCast, moved out of Camera/Camera.lua as they were); Camera/Camera.lua: ns.DepartCamera (what the camera does with one)
Clients: both
Base: b22f539f

## Before / after
- Before: Load Cameras off, Teleport Vision on: a Hearthstone cast showed nothing.
- After: the portal shows as it does with Cameras loaded, without the camera's spin and zoom.
- With Cameras loaded nothing changes, with Visions loaded or not.

## Who relies on the old behavior
- Players: Teleport Vision is off by default, and shows only for who turned it on.
- Other features: the tele camera gets the same events in the same order (ns.DepartCamera). ns.HEARTH_ITEMS, HearthItemSpell, LearnHearthItems, IsHearthToySpell, houseCalls, HouseSpells and DepartEventOf keep their names.
- Other addons: none.
- Tests that encode it: teleportcastmatrix, housetripmatrix, teleportautomatrix, teleportpagematrix, inertatmospherematrix: unchanged.

## States (the matrix)
Visions and Cameras each loaded or not; a Hearthstone, a teleport, another spell; you arrive, it's cancelled, or only the loading screen comes; its key pressed again during the cast or not.
Test: Tools/offline/departcastpartsmatrix.lua forever
Test: Tools/offline/departcastpartsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| depart-cast-parts | parts=visions spell=hearth | none, then none, camera not timed | * |
| depart-cast-parts | parts=visions spell=teleport | none, then none, camera not timed | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: moved code, the same work at each cast. The file sits beside TeleportVision.lua, not in Camera/: modules.lua counts every file there as the cameras' own, off with them. One rare difference: the tele camera's own key pressed in the middle of a real cast no longer makes Teleport Vision open back out as if cancelled when you arrive. A new file: the game has to be restarted, not only /reload. Not seen in game.
