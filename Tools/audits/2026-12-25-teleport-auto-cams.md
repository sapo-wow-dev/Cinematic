# Teleport Vision: Auto Cams off stays off after the update (fix card)
Fix: the update turned the teleport camera on for players with Auto Cams off, who had no scene playing.
Found by: release review v2.1.74
Code: Migrations.lua: ns.TeleportPageFromScene
Clients: both
Base: c497b79c

## Before / after
- Before: updating from v2.1.73 with Auto Cams off, a Hearthstone or teleport spun the camera.
- After: the camera stays off for them; Teleport Vision's own Camera switch turns it on.

## Who relies on the old behavior
- Players: the update isn't out yet, so none.
- Other features: the same function reads old share codes (Profiles/Share.lua), saved profiles, reset points and backups: the same answer there.
- A scene of the player's own (a copy, a When) stays on the Scenes page, which Auto Cams still gates.
- Tests that encode it: teleportpagematrix.lua has Auto Cams on throughout: unchanged.

## States (the matrix)
Auto Cams, Enable Cameras, Teleport Vision and all Visions on or off; the scene as it was, with a copy, or its page off.
Test: Tools/offline/teleportautomatrix.lua forever
Test: Tools/offline/teleportautomatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| teleport-auto | auto=off cameras=on visions=on scene=on | tele | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more setting read, once ever. Not seen in game.
