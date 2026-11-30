# Profiler: slow-call own times right for parts reported after the fact (fix card)
Fix: my A5 fix (51bde4b) took every ns.ProfileAdd part as ending when reported; Frames.lua reports its pass's and combat list's parts in a batch at the end, some as sums of pieces, so they held the wrong parts
Found by: the deep recording 2026-11-30 11:02 (Forever): "frames pass: combat list" and GetCombatShownFrames, one 5.8 ms stretch, each claimed ~2.4 ms of its own (both named as hidden time)
Code: Profiler.lua: ns.ProfileAdd (optional start), Record, SlowOwn, NoteSlow (ties sorted by name); Frames.lua: 18 ns.ProfileAdd calls given their start
Clients: both
Base: HEAD

## Before / after
- Before: a part reported with ns.ProfileAdd(name, ms) was placed at [report time - ms, report time]. Reported at the
  end of the pass, "frames pass: combat list" sat after its real stretch, beside GetCombatShownFrames instead of
  around it; the sums ("rows' rules", "rows' ticks") were placed as one stretch they never were. Own times and the
  analyzer's hidden time were wrong for them.
- After: ns.ProfileAdd(name, ms, kb, started): a part given its start (debugprofilestop(), as Frames.lua's stamps are)
  is placed exactly. A part given none sits in whatever was still running as it was reported, holds no part, and gets
  no own figure (it may be a sum of pieces). Frames.lua passes the start for every one-stretch part (switches, combat
  list, rest of setup, mouse hover, peeks, cooldown bars, groups, unit frame parts, death and minimap, after; the
  combat list's fight target, place lists, fight ticks, spellbook bars, added frames, change check; the quest
  tracker walks); "targets", "applying" and the rows' sums stay without.
- Players: nothing (profiling only; Frames.lua's calls run only while recording).

## Who relies on the old behavior
- analyze.py reads "; own:" (slow_hidden): unchanged format.
- Tools/offline/perftest.lua calls ns.ProfileAdd with two values (still fine): PASS.
- Tests: profilerslowmatrix.lua's added cell (my pin of 51bde4b): changed with the user's OK.

## States (the matrix)
Test: Tools/offline/profilerslowmatrix.lua forever
Test: Tools/offline/profilerslowmatrix.lua retail
New cells: addedstart (the loop given its start), batched (a stretch reported later with its start around a wrapped
part, a sum reported inside that part). The test now stops the collector during a cell and reads past the line's
", memory -N KB: a collection ran in it" clause: a collection running mid-cell, at random, had made a cell read
"no slow call" (seen on the batched cell, both codes).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| profiler-slow | layout=added | B 7.0, loop 5.0 ; own: loop 5.0, A 3.0, B 2.0 | B 7.0, loop 5.0 ; own: A 3.0, B 2.0 |
| profiler-slow | layout=batched | * | C 4.0, span 4.0, sum 2.0 ; own: A 5.0, C 2.0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/profilerslowmatrix.lua | layout=added pin | B 7.0, loop 5.0 ; own: loop 5.0, A 3.0, B 2.0 | B 7.0, loop 5.0 ; own: A 3.0, B 2.0 | user, 2026-11-30: "Yes, change the pin (Recommended)" |

## Risk
low: dev tool. A sum part that held wrapped calls (deep runs: the rows' rules call ns functions) is placed in what was
running, and those calls are its siblings there: that one's own time reads low, never high. Not proven offline: the
next deep run's combat list lines (ledger).
