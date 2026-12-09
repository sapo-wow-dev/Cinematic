# Exit Calm Timer when healthy: the fight's end stamped at its end (fix card)
Fix: the Calm Timer's "since the fight" stamp (lastFightAt) was set only by a run of the tick's second half during the fight; since b091cb5f that half runs in a fight only when something changes, so with no frame fading the last stamp could be the fight's start, and after a fight longer than the Calm Timer, Exit Calm Timer when healthy never cut it
Found by: checkup 2026-12-09 (Tools/checkups.md, v2.1.45..9ec7bfbb; b091cb5f)
Code: Core.lua: OnUpdate, the second half (lastFightAt, the healthy check)
Clients: both
Base: ad231a24

## Before / after
- Before: Exit Calm Timer when healthy on, no frame of yours fading (every Show in row off, the frames pass resting), a fight longer than the Calm Timer, health and power full at its end: the Calm Timer ran its whole length (the letterbox, tint, music and cameras kept their fight state), as if the box were off.
- After: the first run of the second half out of the fight stamps the end (a fight's end wakes it at once), so the Calm Timer is cut at once once you're healthy, whatever the fight's length. With frames fading (most players) nothing changes: the frames pass marked the second half due every 0.5 s or less in fights, so the stamp was already within half a second.

## Who relies on the old behavior
(`python -I Tools/audit.py refs lastFightAt calmEndsAtFull calmTrace`, every hit read.)
- Players: only Exit Calm Timer when healthy with no frame fading; the old stamp could only be earlier, never later, so no one waited less than they asked before.
- Other features: ns.OnCalmEnd's min(lastFightAt, cut) and the zone change's reset to -math.huge are unchanged; the "healthy N sec after the fight" and "calm timer ended" log lines now count from the fight's end.
- Atmosphere/Music.lua keeps its own combatMusic.lastFightAt the same way (a new finding, Tools/checkups.md; not this fix).
- Tests that encode it: none before this (Dev/VitalsRecoverTest.lua prints the settings only).

## States (the matrix)
The real update tick, every 0.1 s: Exit Calm Timer when healthy on or off, frames resting or fading, a fight of 2 s or 20 s (Calm Timer 10 s), health full or low at its end; both clients. Stand-in gaps settled in the test: UnitOnTaxi false (its stub said a flight ran), the plates seen (the stand-in never marks them), no chat walk.
Test: Tools/offline/calmhealthymatrix.lua forever
Test: Tools/offline/calmhealthymatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| calm-healthy | box=on frames=resting fight=20s health=full | not cut | cut +0.0s |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more boolean read per second-half run. Not proven offline: the second half's first run after a real fight's end coming at once with the frames resting (Tools/tests/vitals-recover.md Q6).
