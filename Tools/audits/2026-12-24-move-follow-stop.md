# Follow while moving: let go for a panic and as a fight starts (fix card)
Fix: the game's camera follow was switched on again by a step after /cine panic, and stayed on as a fight began.
Found by: v2.1.73 release review (B143)
Code: Camera/Camera.lua: ns.MoveFollowCheck and its event frame
Clients: both
Base: a2b63c4b

## Before / after
- Before: after /cine panic the first step set cameraSmoothStyle and cameraYawSmoothSpeed again; as a fight began they stayed ours until the next check found the lockdown.
- After: nothing is set while paused; a fight's first event lets go. Starting and stopping, and the fight's end, are as before.

## Who relies on the old behavior
- Players: only with Follow while moving on (Follow Turns' tab). Their own two settings come back sooner.
- Other features: Core's tick calls the same check (slow); it reads the same answer.
- Other addons: none.
- Tests that encode it: none (Tools/offline/followturns.lua tests ns.FollowMovingState, unchanged).

## States (the matrix)
Paused or not; a step, a stop, a fight starting, a step in it, its end.
Test: Tools/offline/movefollowstopmatrix.lua forever
Test: Tools/offline/movefollowstopmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| move-follow-stop | paused=no event=fight | held | let go |
| move-follow-stop | paused=yes | held | let go |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more condition on a switch already let go in fights. Not seen in game.
