# Mouse Look: a key press refused in a fight gives the right button back after it (fix card)
Fix: Clicks on Gamepad: with Cinematic stopped (/cine panic), the Mouse Look key pressed in a fight kept your right click until pressed again
Found by: release review of v2.1.77, 2026-12-27 (B238); in v2.1.76 too, since de675913
Code: Camera/MouseLook.lua: PadMake's key.Pressed
Clients: both
Base: 1c419994

## Before / after
- Before: the secure key turns the right button's job on by itself; Mouse Look then refused to start, and nothing took the job back.
- After: refused, the job goes back as the fight ends. In the fight only the key can: the game lets nothing else change it.

## Who relies on the old behavior
- Players: none.
- Other features: the key out of fights already did this.
- Other addons: none.
- Tests that encode it: none (mouselook.lua as before).

## States (the matrix)
Mouse Look on or off as the fight starts, Cinematic stopped in it or not, one press or two.
Test: Tools/offline/padrefusedmatrix.lua forever
Test: Tools/offline/padrefusedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| pad-refused | start=off stopped=yes press=1 | fight=ours after=ours | fight=ours after=game |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one call per refused press. Not run in game.
