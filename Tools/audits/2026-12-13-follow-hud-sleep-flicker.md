# Shoulder Cam, Follow HUD: the game's stacked frames no longer flicker while you stand still (fix card)
Fix: standing still, each time the game laid out its stack above the action bars, the cast bar, swing timers and Cooldown Manager rows in it were drawn for one frame where the game has them, the whole slide away
Found by: the user, 2026-12-13 ("some frames are flickering like the cast bar"); seen in game, run q76ea: 8 of 8 layouts, up to 218 units across and 10 up
Code: Camera/ShoulderCam.lua: followRest.HookStacks, Laid, AtOnce
Clients: both
Base: b815dc07

## Before / after
- Before: the game lays its stack out in its own update, each frame in it back on the game's place. At rest the driver's frame is hidden, on a timer (2026-12-03); the move wakes it, but a frame shown in the middle of the updates first runs its own on the next frame. Awake, its update comes after the layout: never drawn. On the game's layouts since the driver rests; on the Cinematic layout since 38c40d20 (2026-12-13, not released), which leaves them in the stack.
- After: as the stack's layout ends, if it woke the driver from its rest, the follower's look comes at once. The next frame's look still comes.

## Who relies on the old behavior
- Players: nobody.
- Other features: Dev/ShoulderCamTest.lua and PerfTest.lua call ns.ShoulderFollowStep themselves; not changed. The resting driver sleeps as before (shoulder-drive's rest checks).
- Tests that encode it: none.

## States (the matrix)
Our loop asleep or awake x laid out in the game's update or before every update x Edit Mode open or not. In game: followtest dips (run q6f30, WoW Forever: 0 of 432 frames drawn off their place).
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| stack-laid | loop=asleep laid=in an update editmode=no | slid -180, off it 10 of 10; asleep each time | slid -180, off it 0 of 10; asleep each time |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more follower look at a layout that wakes it, standing still. A frame the game locks in a fight can't go back over, as before. Not seen in game: retail.
