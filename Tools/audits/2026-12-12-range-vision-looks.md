# Range Vision: the camera's two looks, a click line left on screen, and its art (fix card)
Fix: Camera breathes undid your own zoom and read as yours to our other cameras; Camera leans turned the camera in range and could bring up the game's experimental camera warning; a click line froze on screen if Range Vision was turned off within a second; three of Click's pictures weren't in the download
Found by: audit 2026-12-12 (Range Vision, before its first release)
Code: Visions/RangeLooks.lua: MoveZoom, Breathe, Lean, ns.RangeLeanOff, Wake, ns.RangeLooksNewTarget; Core.lua: ns.QuietCameraWarning; Camera/ShoulderCam.lua: QuietWarning, ns.ShoulderTurnsToTarget, ApplyShoulderCam; Options.lua (Tracer's tile); .pkgmeta; Tools/check-toc.py
Clients: both
Base: 5baa509c

## Before / after
- Breathes, before: zoomed straight through the game, over another camera of ours; coming back it went to the zoom you had, undoing one you made meanwhile; it threw you out of first person. After: through our camera system, one camera at a time (it waits for its way back), never more than it went out, not at all once you've zoomed yourself, and not from first person.
- Leans, before: the game's enemy focus went on at your strengths, so it turned to an enemy in range, and the warning could come up with Shoulder Cam off; Turn to enemy ticked with Shoulder Cam off kept it from leaning. After: it starts at 0, the warning kept quiet as Shoulder Cam does, and only Shoulder Cam's own live turn stops it.
- Click line, before: left as it was. After: gone at once.
- Art: copies of Streak, Glow and Beam as Textures/RangeArt_streak, _lineglow and _beam. check-toc.py fails on a picture our code names that isn't there, isn't packaged, or sits in a folder left out.

## Who relies on the old behavior
- Players: none yet (dev copy only). Shoulder Cam: the same warning code, moved to Core.lua.
- Other features: ShoulderCam's ns.ResetShoulderSession (Tools/shoulder-sim) still resets the warning.
- Tests that encode it: rangelooks-snapshot.txt names the three pictures (38 lines): renamed, byte for byte the same pictures.

## States (the matrix)
Breathes: from 10 yards or first person, what you do meanwhile, another camera as it goes out or comes back. Leans: Shoulder Cam on or off, its Turn to enemy on or off. Click: each line, the page off, every look off, or left on.
Test: Tools/offline/rangecameramatrix.lua forever
Test: Tools/offline/rangecameramatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-breathe | from=10 | * | * |
| range-breathe | from=firstperson | * | * |
| range-lean | turn=off | turned in range, leans out of range, warning could show, yours back | straight in range, leans out of range, warning quiet, yours back |
| range-lean | shoulder=off turn=on | straight in range, stays out of range, warning could show, yours back | straight in range, leans out of range, warning quiet, yours back |
| range-clickoff | off=page | flew, then left on screen | flew, then gone |
| range-clickoff | off=looks | flew, then left on screen | flew, then gone |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/rangelooks-snapshot.txt | the click line's picture names | Streak, Glow, Beam | RangeArt_streak, RangeArt_lineglow, RangeArt_beam (the same pictures) | the user, 2026-12-12 |
| Tools/offline/rangepress.lua | its row (the labels, in this commit too) | Press out | Too far | the user, 2026-12-12 |

## Risk
low: dev copy only, but for the warning's move to Core.lua (Shoulder Cam, every player). Not proven offline: that the warning stays away on retail, and the camera itself.
