# Profiler: a timed call run again inside itself is part of its own row, once (fix card)
Fix: a label set off again inside itself was listed as its own part (a section) or counted twice in its row (a part)
Found by: audit 2026-11-28 (profiler audit, item D: "Unit power keep")
Code: Profiler.lua: ns.Profiled's wrapper, Finish, StopProfile, the watcher (an `open` set of labels running)
Clients: both
Base: HEAD

## Before / after
- Before: "Unit power keep" (Style/UnitStyle.lua Kept) runs KeepColor, which sets the power fill's color; the fill's
  SetVertexColor hook runs Keep, so Kept again inside itself: the section listed "Unit power keep" as its own part.
  A part run inside itself went into its one row twice (K 3 ms + its inner 1 ms read "K 4 ms x2").
- After: while a label runs, a call of the same label inside it runs untimed (its time is in the outer call's):
  "K 3 x1", no part of its own. The set is cleared when a section ends and at each frame's end, so a part that
  errored can't leave its label untimed.
- "Unit power keep" still shares cost with "Unit frame dress": its callback dresses the frame, timed as its part
  (as a flat profiler lists it; not changed).

## Who relies on the old behavior
- Other features: none read the rows but the Profiler page and analyze.py. Recursion of ns functions in deep runs
  now reads once too.
- Tests that encode it: profilerstepmatrix, profilerslowmatrix, profilererrormatrix, wrappertest.py, newtimers.lua:
  unchanged, PASS.

## States (the matrix)
The call set off inside: the same label or another; the outer one runs as a section or as a part.
Test: Tools/offline/profilerselfmatrix.lua forever
Test: Tools/offline/profilerselfmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| profiler-self | callee=itself runs=section | K 3 x1 [K 1 x1] | K 3 x1 |
| profiler-self | callee=itself runs=part | T 3 x1 [K 4 x2] | T 3 x1 [K 3 x1] |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev tool, profiling only (two table writes per wrapped call, in the calibrated cost). A label that legitimately
runs a different call of the same label inside it (two frames' Kept) reads as one call: its time is still in the row.
