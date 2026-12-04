# Update tick + nameplates: a target or mouseover fade steps just its plates (fix card)
Fix: each tick of a 1.5 s target or mouseover fade in CineMode ran the whole plates pass (~0.34 ms with 2 to 4 plates) and every part of the tick's second half (~0.32 ms more), for one plate's fade
Found by: /perf 2026-12-04 (run 00:47, Forever open world: "tick rest ran: plates woken" 9% of frames, UpdatePlates 0.064 ms a frame)
Code: Effects.lua: ns.UpdatePlates, ns.plates.FadeStep (new); Core.lua: idleTick.RestDue, idleTick.RestMovingBesidesPlates (new), the tick's second half (platesOnly)
Clients: both
Base: 6936ac42

## Before / after
- Before: after your target or the mouse changed in CineMode, every tick of the plate's fade (about 33 a second for 1.5 s) ran the whole nameplates pass (its game settings, plate kinds, names, guild line, filtered plates) and the whole second half of the tick (ready icons, tint, game settings, music, combat rows, tooltip, flight), all finding nothing new but that plate's fade.
- After: the first tick after the change runs the whole pass as before; the ticks after it step only the target's and mouse's fades and their plates (ns.plates.FadeStep), and the second half runs only the plates between its 0.1 s runs. The plates look the same tick by tick (a full refresh after each changes nothing). Anything else changing (an event the pass wakes on, a setting, a plate kind's flags, CineMode, a fight, the place) brings the whole pass and every part back at once; SameAsBefore's own 0.5 s (2 s at rest) at the latest.

## Who relies on the old behavior
- Players: nothing saved; the fades' look is the same.
- Other features: idleTick.RestMoving / RestFading read ns.plates.quiet (unchanged: false while the fade moves, so the pace stays full for a smooth fade); Plate keeper and plate parts (UpdatePlateParts runs in the fade step too); the Calm Timer's lastFightAt (set in the second half's whole runs: every 0.1 s at most instead of every tick).
- Other addons: none.
- Tests that encode it: Tools/offline/platefadeonly.lua (extended: the fade step's alphas tick by tick against the whole pass), idletick.lua (plates fading: every tick, still true for the plates), tickrestmatrix.lua (old code now includes ns.perfOld.plateFadeOnly / restPlatesOnly: the same settled states old and new), Dev/PerfTest.lua's RestDue wrapper (passes the new answers on).

## States (the matrix)
The change (your target, the mouse onto a plate, your target cleared, a unit's flags, nothing); for the second half: the plates' fade step alone or moving otherwise, and another part moving (the tint) or something changed (dirty) or neither. In CineMode, out of a fight, 8 plates.
Test: Tools/offline/platefadestepmatrix.lua forever
Test: Tools/offline/platefadestepmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-fade-step | change=target | whole 12 same | whole 1 step 11 same |
| plate-fade-step | change=mouse | whole 12 same | whole 1 step 11 same |
| plate-fade-step | change=cleared | whole 12 same | whole 1 step 11 same |
| rest-plates-only | plates=fadeStep other=none | every part | plates only |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none (tickrestmatrix.lua's old code gained three ns.perfOld flags; its checks are unchanged) | | | | |

## Risk
low: the fades step the same (pinned tick by tick against the whole pass, 1315 values, worst 0). What could notice: something the whole pass reads with no event and not in SameAsBefore changing during a fade (a unit row's members) is seen at SameAsBefore's 0.5 s / 2 s, as the existing quiet and roll skips already do. Not proven offline: the game's own plate order and real unit changes mid-fade; the queued in-game check counts the fade steps and the second half's runs.
