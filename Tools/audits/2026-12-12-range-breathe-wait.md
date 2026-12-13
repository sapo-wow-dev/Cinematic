# Range Vision: Camera breathes waiting to ease back in (fix card)
Fix: while the camera couldn't ease back in (another camera has the view, or our zooms are held for up to a minute), every look was redrawn each frame
Found by: audit 2026-12-12 (checkup e6893d10.., Range Vision before its first release)
Code: Visions/RangeLooks.lua: MoveZoom, Breathe, Draw
Clients: both
Base: b09bb26c

## Before / after
- Before: its way back was tried at every frame, with all the looks drawn for it, and with our zooms held it took the view from our other cameras each time for nothing.
- After: tried four times a second, the looks at rest, and the view left alone while our zooms are held. The camera ends at the same place.

## Who relies on the old behavior
- Players: none yet (Range Vision hasn't been in a release).
- Other features: our other cameras (the view they get is no longer taken while zooms are held).
- Tests that encode it: rangecameramatrix.lua (unchanged).

## States (the matrix)
What holds it (nothing, another camera, the zoom guard), then let go, the look turned off, or the enemy gone.
Test: Tools/offline/rangebreathewaitmatrix.lua forever
Test: Tools/offline/rangebreathewaitmatrix.lua retail
Test: Tools/offline/rangecameramatrix.lua forever
Test: Tools/offline/rangecameramatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-breathe-wait | by=camera | out to 11.5, drawn every frame, view left, ended 10.0 | out to 11.5, at rest, view left, ended 10.0 |
| range-breathe-wait | by=guard | out to 11.5, drawn every frame, view taken, ended 10.0 | out to 11.5, at rest, view left, ended 10.0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the camera's way back can start up to 0.25 s later once it's free. Not proven offline: how it feels.
Cost: saves a full draw each frame while it waits; instead one timer every 0.25 s, with one function made once.
