# Shoulder Cam: rests again with the Follow HUD off (fix card)
Fix: with the Follow HUD off, the Shoulder Cam's frame could run every frame until a /reload, standing still too
Found by: checkup 2026-12-13
Code: Camera/ShoulderCam.lua: drive.MaySleep, Settled, ns.ApplyShoulderCam
Clients: both
Base: 51ac8120

## Before / after
- Before: a followed frame's move left a mark (followRest.moved) only the frames' own look takes away. With the Follow HUD off nothing looks, so the mark stayed and the driver never went to its timer. Anyone who turned the Follow HUD off in the same session, or went back to the mouse from the gamepad UI.
- After: the mark counts only while the frames follow. Resting, the slide in's last step (0.01) was then written only at the timer's next look, so the driver now settles once that step is written.

## Who relies on the old behavior
- Players: nobody; the picture is the same. Other features: FollowStep reads the mark itself when the Follow HUD is turned on (a wake).
- Tests that encode it: none. "back in after indoors" in shoulderdrivematrix.lua covers the last step (it failed with the first half alone).

## States (the matrix)
The frames following or not x nothing, their look asked for, unticked in this session, a frame of theirs moved by the game.
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-rest | frames=off after=nothing | every frame | rests |
| shoulder-rest | frames=off after=asked | every frame | rests |
| shoulder-rest | frames=off after=moved | every frame | rests |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: whether its frame runs, and the last 0.01 of the slide. Not proven offline: nothing new is asked of the game.
