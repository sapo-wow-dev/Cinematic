# Update tick: asleep between a frame scan's pieces (fix card)
Fix: the frame scan every 5 s (a piece a tick, ~0.3 s) kept the update tick's OnUpdate running every frame till it was done, though it ran a piece only every 0.03 s
Found by: /perf 2026-12-04, the replay bench (calibrate-still-forever: 7% of frames awake only to count time for the scan)
Code: Core.lua: the tick's OnUpdate (its sleep check: scanSleep)
Clients: both
Base: 6936ac42

## Before / after
- Before: standing still in CineMode, the tick slept between its 0.1 s looks, except during a scan: then it woke every frame to see whether 0.03 s had gone by.
- After: during a scan it sleeps 0.03 s between pieces (idleTick.Sleep, its timer), as it does between its looks. The scan's pieces run at the same pace; nothing else changes.

## Who relies on the old behavior
- Players: nothing saved, nothing seen.
- Other features: idleTick.Sleep / Resume (the look still wakes it at once for anything busy: a fight, the mouse, a wake); ns.BuildManagedListStep (runs at the tick's runs as before).
- Other addons: none.
- Tests that encode it: Tools/offline/tickrestmatrix.lua (its old code now includes ns.perfOld.scanSleep: the same settled states at the same times, old and new, on the still and quest minutes).

## States (the matrix)
A scan under way or not, quiet or busy, CineMode or not, the second half due or not: every recorded minute's own states, old code against new.
Test: Tools/offline/tickrestmatrix.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none (the tick's frames awake only; every settled state the same, tickrestmatrix) | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the bench minutes give the same settled states old and new. Cost: a C_Timer.After and two SetScript calls per scan piece (~11 every 5 s) instead of ~3 early returns each. Bench (calibrate-still, profiled): the tick 27.2 -> 22.5 runs a second, 25% -> 21% of frames.
