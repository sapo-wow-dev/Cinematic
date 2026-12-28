# Fighting friends' nameplates: errors in their fade (fix card)
Fix: an error in the fade of a fighting friend's nameplate went to the game every frame, past Cinematic's own error stop
Found by: release review of v2.1.78 (B261), 2026-12-28
Code: Plates/PlateFighting.lua: its OnUpdate, Go
Clients: both
Base: a10b62b3

## Before / after
- Before: a raw OnUpdate: each frame's error reached the player, and the safety stop never saw them.
- After: ns.SetOnUpdate, as every other loop: caught, told once, stopped after five. Stopped, a plate goes to its level at once, no fade.

## Who relies on the old behavior
- Players: none; without an error the fade is the same.
- Other features: Effects.lua reads ns.PlateFighting.Level, unchanged.
- Other addons: none.
- Tests that encode it: none (platefighting, platefightingkit run as before).

## States (the matrix)
Errors or none; the fight starting or ending.
Test: Tools/offline/platefightstopmatrix.lua forever
Test: Tools/offline/platefightstopmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-fight-stop | errors=always now=started | got out=yes level=1 | got out=none level=1 |
| plate-fight-stop | errors=always now=ended | got out=yes level=0 | got out=none level=0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the line is on Never for everyone to start with.
