# Performance mode: a cost recorded at Lighter isn't halved again (fix card)
Fix: a recording made with Lighter already on had its measured cost halved a second time on the card
Found by: audit 2026-12-27
Code: Profiler.lua: LeverPaces (new), ns.StartProfile, ns.StopProfile; ProfilerPage.lua: DrawPerf
Clients: both
Base: 4c62b48b

## Before / after
- Before: Shoulder Cam recorded at Lighter, 0.006 ms, read "0.006 > about 0.003 ms a frame", and the total claimed the same saving again.
- After: the card says 0.006, what it measured, and the total's saving is against about double that. With Lighter turned off since, the card says about 0.012. A lever switched during the recording has no figure: its card asks for a new recording.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PERF_LEVERS perfCards perfCosts DrawPerf lastProfile`, read every hit.)
- Players: no setting read differently or changed. The saved last recording gains one small table (lighter); one saved before has none and reads as it did.
- Other features: By feature and the Recording tab don't read it. Tools/perf/analyze.py and features.py don't read it.
- Other addons: none.
- Tests that encode it: none. Dev/PerfTest.lua perflevers compares two recordings itself.

## States (the matrix)
Each lever; the switch while it recorded (unknown, full, lighter, changed on the way); the switch now.
Test: Tools/offline/profilerleverpacematrix.lua forever
Test: Tools/offline/profilerleverpacematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| perf-card-pace | recorded=lighter now=full | card 0.020, total 0.020 | card 0.020>0.040, total 0.040 |
| perf-card-pace | recorded=lighter now=lighter | card 0.020>0.010, total 0.010>0.010 | card 0.020, total 0.020>0.020 |
| perf-card-pace | recorded=changed now=full | card 0.020, total 0.020 | card record first, total record first |
| perf-card-pace | recorded=changed now=lighter | card 0.020>0.010, total 0.010>0.010 | card record first, total record first |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the Performance mode tab's figures. A recording made at Lighter before this fix can't be told apart and still reads as Full pace until the next one.
