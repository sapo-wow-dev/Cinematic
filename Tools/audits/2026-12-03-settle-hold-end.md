# Update tick: a settle hold let go comes back before its end (fix card)
Fix: once 7bd34667 let a hard wake's hold go (nothing moving 0.2 s after it), a fade of the tick's second half starting a moment later stepped 10 times a second
Found by: audit 2026-12-03 (the settle hold, /cine debug perf settlecheck run qa630)
Code: Core.lua: ns.Pace, idleTick.Held (new), idleTick.BusyWhy
Clients: both
Base: 841ae9e1

## Before / after
- Before: after your target, the zone, a mount or a cast changed, with nothing fading 0.2 s on, the tick went quiet for good. A fade of nameplates, the tint, the letterbox, music or the ready icons that started a moment later (your target's plate coming up, the zone's tint seen at its 0.2 s look, music for a camera starting on a mount) moved in 10 steps a second. An effect wanted on or off (NoteEffects) was let go at once, its grace being the last hard wake's.
- After: the hold keeps its end (the longest fade time + 0.5 s, as before 7bd34667): let go while nothing moves, the full pace again while something of it moves before the end. Never longer than the old whole hold.

## Who relies on the old behavior
- Players: nothing saved; the tick's pace only.
- Other features: Camera/Director.lua (QUIET_STEP while pace.quiet), Effects.lua plate keeper (pace.fight only), Atmosphere/Tint.lua's effect preview (sets busyUntil: unchanged, now kept to its end while the preview's tint moves).
- Other addons: none.
- Tests that encode it: Tools/offline/idletick.lua (hard wake let go, nothing fading: kept; its late-fade OPEN cases now Checks), Dev/PerfTest.lua walkpace (a target change a second: still lets go with nothing moving) and settlecheck (its watcher read busyUntil cut to now: now idleTick.Held).

## States (the matrix)
The change (a hard wake, CineMode coming on, an effect wanted), the moment (within the grace, after it within the hold, past its end), something moving at the grace or not, what moves at that moment (nothing, plates, a frame), new code or ns.perfOld.settle. In CineMode, out of a fight, standing still.
Test: Tools/offline/settleholdmatrix.lua forever
Test: Tools/offline/settleholdmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| settle-hold | change=hard time=mid now=plates code=new | quiet | full |
| settle-hold | change=effect time=early now=plates code=new | quiet | full |
| settle-hold | change=effect time=mid now=plates code=new | quiet | full |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none (the idletick.lua cases flipped were OPEN: not counted, failing before) | | | | |

## Risk
low: the pace is never full longer than before 7bd34667; quiet holds stay quiet with nothing moving. Cost: idleTick.SettleDone each frame of a hold (~9 us measured, cold, qa630) instead of only until it let go: about 0.7 ms over a 2 s hold at 42 fps. Not proven offline: the real order of the plates' flags after a target change (run settlecheck again: no hard hold with a second-half fade at the quiet pace).
