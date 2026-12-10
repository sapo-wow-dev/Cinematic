# Show me: the camera demo stopped partway zooms back (fix card)
Fix: stopping the Auto Cams demo (its Stop, the window closed, a fight or a profile switch stopping it) partway left the zoom where the path had it, up to 4 yd from where it began
Found by: audit 2026-12-09 (checkup, 9d4906c1)
Code: Profiles/ShowMe.lua: StopOrbit, ns.StopShowMe
Clients: both
Base: 316f3ae9

## Before / after
- Before: the demo goes out (or in) 4 yd and back over its 6 seconds; stopped in the middle, the camera stayed 4 yd off your zoom.
- After: stopped by the demo's own stop, one zoom move sends it back to where it began. Taken by you (scroll, drag), it stays where you took it, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs StopOrbit StopShowMe PlayerTookCamera`.)
- Players: none saved.
- Other features: the camera lock's letGo (you took it): StopOrbit(what), no zoom back. OrbitStep's own stops (the end: the path is back by then; a move refused: another camera has it): no zoom back. ns.StopShowMe's callers (the window's Stop, closing it, the tour's next demo, fights, profile switches): zoom back.
- Other addons: none.
- Tests that encode it: none of the orbit's zoom before this matrix.

## States (the matrix)
How it stops (its end, its Stop, your camera input) x when (early, the middle, late in the turn).
Test: Tools/offline/showmezoombackmatrix.lua forever
Test: Tools/offline/showmezoombackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| showme-zoom-back | stop=button | * | back |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Auto Cams' demo only. The move back is the game's zoom at your zoom speed, one command (it may land a little off, as any game zoom). Not proven in game. The demo started again right after a stop starts from where the camera is mid-way back (as before, it starts from where the camera is).
