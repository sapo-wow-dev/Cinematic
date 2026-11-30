# Profiler: a step handed over already wrapped is recorded once (fix card)
Fix: Core.lua's Step timed a step and its ns.Profiled wrapper timed it again: two rows (deep runs: "X" and "ns.X"), or one row counted twice (SetEntryAlpha)
Found by: audit 2026-11-28 (profiler audit B3)
Code: Profiler.lua: ns.ProfileStep, ns.StartProfile (the deep stepNames loop removed)
Clients: both
Base: HEAD

## Before / after
- Before: Step(ns.UpdateTint, ...) in a deep run: ns.UpdateTint is the deep wrapper, so ProfileStep recorded
  "UpdateTint" and the wrapper "ns.UpdateTint", both under "Update tick" with the same time (the analyzer merged them
  by name). Normal runs: ns.SetEntryAlpha is ns.Profiled("SetEntryAlpha") and handed to Step: both records went into
  the one "SetEntryAlpha" row, its ms and calls twice the real figure.
- After: ProfileStep leaves a wrapped function to its wrapper: one row, the wrapper's label ("ns.UpdateTint" in a
  deep run, "SetEntryAlpha" in any).

## Who relies on the old behavior
- Other features: analyze.py rows() merges "X" / "ns.X" (still fine with one); its regression key strips "ns.".
- Tests that encode it: Tools/offline/profilerslowmatrix.lua's step cell pinned the double row (my pin of 51bde4b,
  2026-11-30): changed with the user's OK.
- Old deep recordings have "UpdateTint" rows; new ones only "ns.UpdateTint": the analyzer's (section, name without
  "ns.") key matches them. "SetEntryAlpha" in normal runs halves against older recordings: that's the fix.

## States (the matrix)
The step: a plain ns function, one wrapped under its own label, one wrapped under its key's name; a normal or deep run.
Test: Tools/offline/profilerstepmatrix.lua forever
Test: Tools/offline/profilerstepmatrix.lua retail
Test: Tools/offline/profilerslowmatrix.lua forever
Test: Tools/offline/profilerslowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| profiler-step | step=plain run=deep | UpdateX 2 ms x1, ns.UpdateX 2 ms x1 | ns.UpdateX 2 ms x1 |
| profiler-step | step=labeled | Update X 2 ms x1, UpdateX 2 ms x1 | Update X 2 ms x1 |
| profiler-step | step=samename | UpdateX 4 ms x2 | UpdateX 2 ms x1 |
| profiler-slow | layout=step | ns.S 6.0, S 6.0 ; own: ns.S 6.0, A 4.0 | ns.S 6.0 ; own: ns.S 6.0, A 4.0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/profilerslowmatrix.lua | layout=step pin | ns.S 6.0, S 6.0 ; own: ns.S 6.0, A 4.0 | ns.S 6.0 ; own: ns.S 6.0, A 4.0 | user, 2026-11-30: "Yes, change the pin (Recommended)" |

## Risk
low: dev tool. A wrapped step that errors inside Step's xpcall: its wrapper (a part, not a section) never finishes,
and ProfileStep no longer records it either, so that call's time is only in "Update tick" (before: in the step's row).
