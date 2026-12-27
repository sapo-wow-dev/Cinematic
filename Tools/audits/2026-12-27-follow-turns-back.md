# Follow Turns: what it takes back as you walk off (fix card, B157, B217)
Fix: as you walked off with a turn of ours still in the view, /cine panic didn't stop the view turning (up to 2.4 s), and a quick right click made the rest of it come round faster, or snap.
Found by: release review 2026-12-25 and 2026-12-26
Code: Camera/CameraFollower.lua: Step, Sleep
Clients: both
Base: b890eac7

## Before / after
- Before: /cine panic in those 1 to 2.4 s: the view went on turning till it was behind you. After: it stops where it is.
- Before: a quick right click in them stopped the view for the click, and the time lost was made up after: faster, up to a snap of about 19 degrees. After: it waits for the click, then goes on at the pace it had.

## Who relies on the old behavior
- Nobody known. Steering with the button held (B216) ends the take-back before either line. Follow Turns switched off meanwhile still brings the rest round, as card 2026-12-26-follow-turns-steer.md says.
- The swing of the game's own is about 2.5 s: a click late in the longest take-back ends it that much after the swing.

## States (the matrix)
Stopped or not, the walk going on or ending; no click, or one early, in the middle or late in it.
Test: Tools/offline/followturnsbackmatrix.lua forever
Test: Tools/offline/followturnsbackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-turns-back-stopped | stopped=yes walk=goes-on | view moved | view left alone |
| follow-turns-back-click | click=early | * | even, all of it back |
| follow-turns-back-click | click=middle | * | even, all of it back |
| follow-turns-back-click | click=late | * | even, all of it back |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with Follow Turns on (it ships off), in the first 1 to 2.4 s of a walk. Not proven in game.
