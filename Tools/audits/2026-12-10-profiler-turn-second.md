# Profiler: the second after you stop turning no longer reads "turning" (fix card)
Fix: a camera input noted at the last sample's own time counted again for the next second (>= instead of >)
Found by: audit 2026-12-09 (checkup, profilerreadout FAIL)
Code: ProfilerPage.lua: DoingNow
Clients: both
Base: 4d173a55

## Before / after
- Before: on the Profiler's saved seconds and its digest's CineMode lines, the second after you let go of the mouse (or stopped a turn) still said "turning": its figures went into the turning average.
- After: a second counts as turning only for a camera input after the sample before it.

## Who relies on the old behavior
(`python -I Tools/audit.py refs DoingNow ProfilerDoing GetLastCameraInput`.)
- Players: none saved; only the Profiler page's per-second "doing" marks and its digest lines.
- Other features: ns.ProfilerDoing (Dev perf city1206 reads the marks). GetLastCameraInput itself unchanged.
- Other addons: none.
- Tests that encode it: Tools/offline/profilerreadout.lua "each second's doing saved" wants 0,1,2,0 (it FAILed on the old code, 0,1,2,2; passes now).

## States (the matrix)
When the last camera input was noted against the two samples: none, at the sample before's own time, between, at the new sample's time.
Test: Tools/offline/profilerturnmatrix.lua forever
Test: Tools/offline/profilerturnmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| profiler-turn-second | input=atlast | turned | still |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Profiler page only (dev readings of where CPU goes). An input noted in the exact frame of a sample now counts for that sample's second only; mouselook and held turn keys are still read at the sample itself.
