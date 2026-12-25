# DBM's timer bars: found at the first bar again (fix card)
Fix: with DBM, its timer bars could stay on screen up to a minute in CineMode after the first timer.
Found by: v2.1.73 release review (B145)
Code: Frames.lua: ScanAddonFrames; Support/DBM.lua: late = true on the timer bars row
Clients: both
Base: a2b63c4b

## Before / after
- Before: DBM's unnamed anchor is there from login and is known only by its first bar. That bar doesn't move UIParent's count of children, so the walk that finds it was skipped until the minute's full look.
- After: while DBM is loaded, its bars' row is on and the anchor isn't found yet, the walk is made every round (a few seconds), as before 2026-12-23. Once found, or for anyone without DBM, the walks rest as they do now.

## Who relies on the old behavior
- Players: only DBM users. Cost for them until the first bar of a session: one walk over UIParent's children every scan round (0.87 ms measured with 570 children, 2026-12-18), what every player paid before the rescan gate.
- Other features: ns.ScanWalkDue is unchanged and still asked each round. No other row has late.
- Other addons: none.
- Tests that encode it: rescangatematrix.lua pins a match row without late at found=no after one round: unchanged.

## States (the matrix)
The row on or off; one round after the first bar, or twelve.
Test: Tools/offline/latematchmatrix.lua forever
Test: Tools/offline/latematchmatrix.lua retail
Test: Tools/offline/rescangatematrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| late-match | row=on rounds=1 | * | held=yes resting=yes |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with DBM. DBM isn't installed here, so not seen in game.
