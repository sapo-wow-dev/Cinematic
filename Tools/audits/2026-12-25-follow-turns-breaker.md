# Follow Turns: an error in its loop stops the loop, not the camera (fix card)
Fix: Follow Turns' frame loop was set raw: an error in it went to the game every frame, and nothing it held was let go (B159).
Found by: release review v2.1.74
Code: Camera/CameraFollower.lua: Wake, Sleep, the loop's ns.SetOnUpdate
Clients: both
Base: 993c4223

## Before / after
- Before: an error that kept coming ran on every frame, with the view left off and the game's camera follow held off.
- After: the loop is turned off after repeated errors, as every other loop of ours, and the game's follow is let go. A safety stop clears it too.

## Who relies on the old behavior
- Players: none.
- Other features: the loop is set once and its frame shown and hidden, so no wrapper is made at each turn key.
- Other addons: none.
- Tests that encode it: none read this frame's OnUpdate.

## States (the matrix)
A glide under way, with an error in the loop never, once or every frame.
Test: Tools/offline/followturnsbreakermatrix.lua forever
Test: Tools/offline/followturnsbreakermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-turns-breaker | error=once | * | no errors, nothing left, loop off |
| follow-turns-breaker | error=always | * | no errors, nothing left, loop off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only seen after an error. A frame costs one protected call more while a turn key is down or the view is off; nothing at rest. Not seen in game.
