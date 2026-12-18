# Update tick: a tint redraw that isn't a fade no longer runs the second half once more (fix card)
Fix: UpdateTint set pace.busy after EVERY redraw (the drift's 0.25 s, the clock's 20 s refresh, a settings change), so the tick's second half (all its parts) ran once more only to find nothing moved. Only a fade needs the every-tick runs.
Found by: /perf 2026-12-18 (forever, normal run 15:36: "tick rest ran: tint" 1.5 runs a second at ~0.5 ms a run; the drift redraw is ~2 a second)
Code: Atmosphere/Tint.lua: UpdateTint (pace.busy); read by Core.lua idleTick.RestMovingBesidesPlates and ns.StartStep
Clients: both
Base: 3cb5edac

## Before / after
- Before: each tint redraw that wasn't a fade (the Drift row, the time of day's colour, a Tint setting changed) made the next tick run the whole second half again, to find nothing to do.
- After: that redraw is drawn once and the second half goes back to what else moves. A fade (CineMode on or off, a preset swap, the inn glow, weather, a zone's blend, the vignette) is unchanged: every tick till it is done, the same colour at its end.

## Who relies on the old behavior
(`python -I Tools/audit.py refs pace.busy tintPace RestMovingBesidesPlates`, 35 offline hits, 4 Dev, 5 cards read.)
- Players: nothing saved. Same colour drawn, same fades; fewer second-half runs while the Drift row or the time-of-day colour redraws.
- Other features: Core.lua idleTick.RestMovingBesidesPlates (busy or Hot -> "tint": runs the part), idleTick.RestFading (reads pace.fading, not busy: unchanged), ns.StartStep(pace.busy, ...) (the held step only for a fade: pace.fading stays true for those, so busy stays true then). Hot() still covers dirty, the day sweep, the death screen, previews. Music has its own pace table (Music.lua), not touched.
- Other addons: none.
- Tests that encode it: restpacematrix.lua sets tintPace.busy by hand (cell tintRedraw: the pace for a redraw), idletick.lua 170-177 and 384-386 (same: sets the flag by hand), settleholdmatrix, fightwakehold, platefadestepmatrix, letterboxfightout, tintcolor; Dev/PerfTest.lua 3417 and 3616 (a run of "tint" with busy off is labelled "tint redraw": still right). Card 2026-12-03-rest-fades-pace.md says "tintPace.busy keeps its meaning (every tick of the second half for a redraw)": this fix changes that meaning for the redraw; declared below.

## States (the matrix)
cause (nothing, the drift's redraw due, the clock's refresh due, a settings change, CineMode on from nothing, CineMode off from full, the vignette wanted from nothing) x the Drift row on/off. Each cell models the tick: UpdateTint, then again each tick while RestMovingBesidesPlates says it moves; outcome = runs taken, colour drawn at the end.
Not in the matrix (Hot() covers them whatever busy says, so busy never was their reason to run): a preview up, the day sweep, the death screen.
Test: Tools/offline/tintbusymatrix.lua forever
Test: Tools/offline/tintbusymatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tint-busy | cause=clock drift=on | runs=2 drawn=0.780,0.620,0.880,- | runs=1 drawn=0.780,0.620,0.880,- |
| tint-busy | cause=refresh drift=off | runs=2 drawn=0.780,0.620,0.880,- | runs=1 drawn=0.780,0.620,0.880,- |
| tint-busy | cause=drift drift=on | runs=2 drawn=0.784,0.627,0.882,- | runs=1 drawn=0.784,0.627,0.882,- |
| tint-busy | cause=refresh drift=on | runs=2 drawn=0.784,0.627,0.882,- | runs=1 drawn=0.784,0.627,0.882,- |
| tint-busy | cause=fadeIn drift=off | runs=92 drawn=0.780,0.620,0.880,- | runs=91 drawn=0.780,0.620,0.880,- |
| tint-busy | cause=vignetteIn drift=off | runs=92 drawn=0.780,0.620,0.880,- | runs=91 drawn=0.780,0.620,0.880,- |
| tint-busy | cause=fadeIn drift=on | runs=92 drawn=0.784,0.626,0.882,- | runs=91 drawn=0.784,0.626,0.882,- |
| tint-busy | cause=fadeOut | runs=13 drawn=-,-,-,- | runs=12 drawn=-,-,-,- |
| tint-busy | cause=vignetteIn drift=on | runs=92 drawn=0.783,0.626,0.882,- | runs=91 drawn=0.783,0.626,0.882,- |

(A fade's last step already drew its target; the run after it only cleared the flag: gone too. Every colour is the same before and after.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none yet | (audit.py oldtests decides) | | | |

## Risk
low-medium: the colour must still end the same (pinned: every cell's drawn colour unchanged, fades unchanged). A fade that ended on a redraw frame is the case to watch: pace.fading is set after the levels move, so busy follows it. Not proven offline: the real tick's order in game (perf tickpace: "tick rest ran: tint" near 0 standing still in CineMode, and the Drift row still moving the colour).
