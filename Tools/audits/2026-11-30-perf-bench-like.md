# Perf analyzer: --bench compares a step's run with an earlier one made in the same state (fix card)
Fix: --bench compared each step's latest run with the run before it, whatever the build, CineMode, faded frames or plates
Found by: audit 2026-11-28 (profiler audit A8)
Code: Tools/perf/analyze.py: bench_report, bench_unlike (new)
Clients: both
Base: HEAD

## Before / after
- Before: a frames-pass run at 40 plates after one at 5 read "+200% (slower)"; one in CineMode after one out of it
  the same, though Dev/PerfTest.lua saves build, inCine, managed and plates with each run.
- After: the "Before" column is the latest earlier run like this one (same build and CineMode, plates within 2 or
  25%, faded frames within 5 or 25%). With none, the latest earlier run is shown, its change column says "not like for
  like: <what differs>" and gives no slower/faster verdict and no median change. A field an older run didn't save
  isn't checked.

## Who relies on the old behavior
- Other features: the /perf skill reads the bench table. Dev/PerfTest.lua writes the runs (unchanged).
- Tests that encode it: none before.

## States (the matrix)
Python, not a kit matrix. The check: `python -I Tools/perf/analyze.py --selftest` (bench_check): a like run before an
unlike latest one is the one compared; only an unlike run: marked, no verdict; build / CineMode / faded frames told
apart, near counts not. Old analyze.py: 5 fail; new: PASS. (No bench runs saved in the SavedVariables here now.)

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none (see States) | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev tool. The tolerances (plates within 2 or 25%, faded frames within 5 or 25%) are a reading, not measured:
a step whose cost moves more with plates than that would still compare runs a little apart.
