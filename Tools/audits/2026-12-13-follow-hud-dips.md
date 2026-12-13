# Shoulder Cam, Follow HUD: the frames no longer dip a few pixels in a fight (fix card)
Fix: with Vertical offset's drop stopped by the action bars, every followed frame dipped 2 to 4 pixels and eased back each time the game laid its stack out again, and stepped a pixel up and down at rest
Found by: the user, 2026-12-13 (a video: the Tracked Bars, 1,167 frames measured)
Code: Camera/ShoulderCam.lua: followRest.Again, FollowStep (the floor), followLift.on
Clients: both
Base: 6a78c2cb

## Before / after
- Before: the floor is worked out from where the frames are, less the drop on them. (1) A frame the game had just put back on its own place was read there as if still dropped: room to spare, so the whole HUD went lower for a step, then eased back. It took a frame of the game's stack (cast bar, swing timers, Cooldown Manager rows) being the lowest: so on the game's layouts since the floor came (1c4de394, v2.1.50), and on the Cinematic layout since 38c40d20 (2026-12-13, not released), which leaves them in it. (2) The drop taken off was the one due, not the one on them, up to half a unit apart: the sum never settled.
- After: those frames go back over first, then the floor is worked out, by the drop that's on them.

## Who relies on the old behavior
- Players: nobody; where the HUD comes to rest is the same (to half a unit).
- Other features: Text on You and combat text read followLift.tilt, not changed. Dev/ShoulderCamTest.lua's follow step calls Room itself.
- Tests that encode it: none (shoulderfloormatrix.lua has Room alone, not changed).

## States (the matrix)
The drop stopped by the floor, with room to spare, none x the lower frame in the stack or not x the stack laid out never, once, every 20 frames x on the same place or really higher.
Test: Tools/offline/followdropmatrix.lua forever
Test: Tools/offline/followdropmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-drop | drop=floored lower=stacked | * | * |
| follow-drop | drop=floored lower=own | * | went 0 to 0; ended 20 and 20 under |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the same reads and places as before, in another order. A frame the game locks in a fight can't go back over, as before. The real game's stack: seen on WoW Forever (q538c: a 10 unit drop on the frames, laid out 34 times, the Tracked Bars 0.00 up or down).
