# Follow Turns: the right mouse button held (fix card, B216)
Fix: with a turn of ours still in the view, holding the right mouse button and running went off at that angle for as long as it was held.
Cause (run q10dc, Forever): the button turns you to the view but for what FlipCameraYaw turned it by. The follower took the view for "behind you" once you steered, and kept its flips. v2.1.74 never took them back; ea088986 only on a walk without the mouse on the camera.
Found by: a player, 2026-12-26 ("it runs at 40 degrees left, or 15 degrees right")
Code: Camera/CameraFollower.lua: Steers, Steer, Step, the mouse hooks, FollowTurnsHandOver
Clients: both

## Before / after
- Before: a turn by key, then the right button (held, or a quick flick) while the view was still off: the rest stayed in it.
- After: while you steer, what we flipped is what the view is off by; the spring brings it round at your Smoothness and never turns you. Let go partway: it glides on (in a walk it can wait up to 2.5 s for the game's own swing). The left button dragging on: ours stops, the rest comes home at your next walk or steering.
- After, Follow Turns switched off meanwhile, or a fight it may not run in: brought round all the same, the angle is of its making.
- Same: a click, a view with nothing of ours in it, a left drag, /cine panic (nothing moves), a flight master's flight.

## Who relies on the old behavior
- Nobody known: the angle left in the view was the bug.

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/camera-sim/world.lua | the right button (Follow Turns' scenes) | didn't turn you, a drag of the view alone | turns you to the view but for our flips (q10dc) | the user, 2026-12-26: "correct the simulator" |
| Tools/camera-sim/sim.lua | ours never turns the view while you hold the camera | every frame | not the frames of Steer | part of the fix, shown to the user |
| Tools/camera-sim/sim.lua | drift 60 mouse on the camera in the fight stays | pressed the right button by a typo | the left one; a scene of its own for the right one, which comes back | shown to the user |
| Tools/camera-sim/sim.lua | the view moved in a fight (right flick) stays | a right drag moved the view off you | gone: it turns you; the steer scenes take its place | shown to the user |

## Risk
medium: anyone with Follow Turns on (it ships off) who steers with the mouse. Not proven in game: Mouse Look, a fight, mounted, retail.

## In game
Run q5f1d (Forever, on foot, out of a fight): 129 degrees of ours brought round with the button held, 0.3 left after 3 s, your facing unchanged (minimap arrow); the user: Yes. Its one FAIL was the test's: it read the count, handed over as forward was pressed in the same moment.
