# Perf analyzer: deep-run rows and the not-timed gap without the profiler's wrappers (fix card)
Fix: in a deep run, a row's net time kept every wrapper run inside it, and the not-timed gap took off every wrapper
Found by: audit 2026-11-28 (profiler audit A2 + A9)
Code: Profiler.lua: ns.Profiled, Finish, Record, ProfileMark/ProfileStep, Calibrate, Summary; Tools/perf/analyze.py: net_ms, untimed_gap, analyze
Clients: both
Base: HEAD

## Before / after
- Before: a deep row's net = its ms minus its own calls x the whole wrapper cost. A section with 24 wrapped calls under
  it read +90% (synthetic run); a cheap part called 20 times read 0 (-100%). The not-timed gap took every wrapper off,
  though the parts' wrappers are already inside the section times: 0.0023 ms of untimed work read -0.012.
- After: the recorder counts, for each row, the wrapped calls run inside its calls (`nested`: every wrapper fully in its
  time) and calibrates the part of a wrapper inside its own row (`overheadIn`). net = ms - nested x overhead - calls x
  overheadIn. The gap takes off only each section's own wrapper outside its time. Synthetic run: every row within 10%
  of the truth, the untimed work within 25%. Older recordings: a section takes all its parts' wrappers off, a part
  only its own (as before).
- Players: nothing changes. While not profiling the wrapper is the same (one check); while profiling it adds one
  counter add (in the calibrated overhead).

## Who relies on the old behavior
- Other features: ProfilerPage.lua reads the summary's fields (none removed; `nested`, `overheadIn` new).
  The /perf skill reads the report's steady lines and the not-timed issue.
- Tests that encode it: Tools/perf/ledger.md's 2026-11-22 analyzer note ("a deep run's not-timed gap is mostly the
  profiler's own wrapper cost"): rewritten, the user's OK below. newtimers.lua, analyze.py --selftest: unchanged, PASS.

## States (the matrix)
Timing, so not a pinned kit matrix (os.clock cells differ run to run; the kit also doesn't export Tools/perf).
The check: `python -I Tools/perf/wrappertest.py` runs Tools/offline/profilersynth.lua (the real Profiler.lua: section A -> B x4 -> C x5,
flat under A, plus untimed U; truth unprofiled, game figure = wall time) and checks net_ms / untimed_gap:
- rows A, B, C: within 25% of the truth (3 runs: -10% .. +10%); 2026-11-28's formula +85..94% (A, B), -100% (C)
- untimed: within 50% of U (3 runs: 0.0020-0.0028 vs 0.0023); old formula -0.012
- an older recording (no nested / overheadIn): section A within 25%
- Real 11-23 18:53 deep run re-read: Update tick 0.845 -> 0.514 ms net; "(not timed)" hidden -> 0.312 ms a frame.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none (see States) | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/perf/ledger.md | 2026-11-22 analyzer note | deep not-timed gap is mostly the profiler's own wrapper cost | only each section's own wrapper outside its time; the rest is inside the sections | user, 2026-11-30: "Yes, change it (Recommended)" |

## Risk
low: dev tool only. ns.ProfileMark/ProfileStep pair through a stack: a Mark without its Step (none: Core.lua's Step
calls both around xpcall) would shift later steps' nested counts, not their times. overheadIn is calibrated in game
with debugprofilestop; offline only os.clock's 1 ms ticks were available (the synthetic run calibrates over 200,000
calls). Not proven offline: the in-game overheadIn figure; read it in the next deep run (ledger).
