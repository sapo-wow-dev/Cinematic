# Follow Turns: a lost view angle is found again (fix card)
Fix: once the view was off behind you by an angle nobody counted, every turn key glided it back to that same wrong angle.
Found by: the user, 2026-12-25 (screenshot: the character always facing left)
Code: Camera/CameraFollower.lua: Lose, Known, Drop (keep), Step (f.stay), ns.FollowTurnsKey, ns.FollowTurnsForget, the mouse hooks; Camera/Camera.lua: ns.MoveFollowSwung, ns.MoveFollowKnown, MoveFollowCheck
Clients: both
Base: 448490d8

## Before / after
- Before: after a drag or a glide cut short (CineMode off), every turn key glided the view back to that same angle off you.
- After, dragged: a turn on the spot leaves the view where it is; your next walk brings it round behind you (Follow while moving's swing, 90 degrees a second). Dragged in mid walk: at the next time you set off.
- After, cut short: the angle is kept, your next turn key glides it home at your Speed.
- Follow while moving off: a dragged view behaves as before (nothing brings it round).

## Who relies on the old behavior
- Players: after a drag, a turn on the spot no longer takes the view along with you, till you walk. The user, 2026-12-25: "Wait for the walk".
- Other features: none; the kept angle is forgotten once a camera of ours has the view.
- Other addons: none known.
- Tests that encode it: none.

## States (the matrix)
Simulator scenes (Tools/camera-sim/sim.lua, "follow seen lost:", "kept:", "not lost:"): dragged standing, in mid walk, in mid
glide with the key down, with Follow while moving off; cut short, turned meanwhile, walked first, dragged since, a camera of
ours since; a reload, right button, clicks, both buttons, a drag then steering, a drag then a walk.

## Expectations changed
None.

## Tried and dropped
The game's saved view 5 on the next turn key (runs q7f9e, qaad4, q4363): it ends behind you, but in under 0.5 s and nothing
slows it; the user: "Too fast".

## Risk
medium: seen by anyone with Follow Turns on (it ships off) after a drag. Not proven in game yet: both new behaviors, a loading
screen that isn't a reload (taken as behind you), in a fight, retail.
