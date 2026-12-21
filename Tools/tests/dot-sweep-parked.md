# Nearby Dots with the minimap parked (B96): test ledger
Goal: Nearby Dots brings the minimap up for ore and herbs on WoW Forever again.
Code: UI/NodeSweep.lua (cursor.NotReady, cursor.MouseOnSpot), Frames.lua (ns.ParkFullSize); test Dev/DotSweepParkTest.lua; offline Tools/offline/sweepparked.lua

## Fix card
- Before: the sweep refused while the faded minimap was parked off screen, which on Forever is every fade since v2.1.61 (5a76e9bb). It never ran.
- After: it starts from the parked spot, moves the map under the pointer, and puts it back off screen. The frames pass does not park it again mid-sweep. Your mouse over the spot it left still counts as on the minimap.
- Who relies on the old behavior: B75 (quest areas kept). No blob setter is written by this fix.
- Risk: the quest areas' blue outline ignores alpha, so it may show at the pointer while a sweep holds the map (step 2 shoots it).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a sweep started from the parked spot hear a dot and bring the minimap up? | forever | open | step node |
| Q2 | Is it parked again after a sweep and on its own spot once up? | forever | open (offline yes) | steps node, areas |
| Q3 | Does a quest area's outline show near the pointer during a sweep? | forever | open | step areas shots |
| Q4 | Are the quest areas still drawn after sweeps? | forever | open | step areas last shot |
| Q9 | In a fight, does the game take C_Minimap.SetTracking off and on again (read back, no blocked action)? | forever | YES: off in all 3 shots' reads, back on while still in the fight, 0 blocked, 0 errors | run 7 (q5803) |
| Q10 | With the switch off in a fight, no arc at the pointer? | forever | YES in 3 of 3 shots (no control shot with it on in a fight) | run 7 (q5803) |

| Q11 | Is a dot found from the parked minimap pinged, and is the ping seen once the map is up? (a player: one ping, never again) | forever | YES: Copper Vein found from parked, 1 PingLocation call (kinds ore), the ring drawn a few units off the dot in both shots (opened, zoomed) | run 8 (qc791) |
| Q12 | Standing still by the dot, does it find and ping AGAIN after each hold (the player: one ping, then never)? Hold 2 by itself (~2 min), hold 3 ended by the skip | forever | YES: find 2 after the natural hold (118.9 s standing still) and find 3 after an ended one: parked again, found again, 1 ping each, ring on the dot in all 3 shots (opened) | run 9 (qc3ed) |

## Plan tree
Q11 yes: the player's report is B96, fixed in v2.1.67. Q11 no (found but no ping drawn): ping after the map is up instead of while parked.
Q9 yes and Q10 no arc: keep the fight fix (the InCombatLockdown skip is gone). Q9 no: no sweep in a fight while Track Quest POIs is on.
Q3 no: done. Q3 yes: the outline needs hiding without SetQuestBlobOutsideAlpha (B75); decide from the shots (a skip while a quest area is near is the fallback).

## Reevaluation before run 4
- Broke: run 1 left the quest reveals on (no sweep in step 2); run 2's shots came after the ~1 s sweep. Run 3 settled Q3 (the arc shows), so run 4 is for the fix the user chose: the Tracking menu's Track Quest POIs off while the sweep has the map (known to drop the area, run q2ad2).
- Unknown: Q5 is the arc gone with the switch? Q6 is the entry back on and are the areas as before? Q7 any blocked action or error? Q8 can these shots show the arc at all (it showed in 1 of 3)?
- Covers: all four in step areas: control shots with the switch disabled (Q8), shots with it (Q5), the map up before and after plus the entry read back (Q6), the kit's error and blocked counts (Q7). Not covered: in a fight (the switch is left alone there), retail.

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| 1 (q2309) | 2026-12-19 | dotsweep | Q1 yes (Copper Vein found from parked, minimap up, shot opened). Q2 yes (back on its own spot once up) | Q3, Q4: the user's Quest areas reveal held the minimap up in step 2, so no sweep ran (test fault: the step left the reveals on) |
| 2 (qb38e) | 2026-12-19 | dotsweep areas | Sweeps run and park again with a quest area around (3 of 3). Q4 yes (area edge drawn on the raised map, shot opened) | Q3: the kit's 1.5 s wait put every shot after the ~1 s sweep, so the clean shots prove nothing |
| 3 (q5565) | 2026-12-19 | dotsweep areas | Q3 YES: shot 1 (071647) draws a checkered blue-white arc at the pointer as the sweep takes the map; shots 3 and 5, also marked as during a sweep, are clean (why not known) | How to hide the arc without SetQuestBlobOutsideAlpha (B75): waiting on the user's choice |
| 4 (q52cf) | 2026-12-19 | dotsweep areas | Nothing new: a Mithril Deposit 98 yd off held the map up (test fault: it needed a dot-free spot) | Q5-Q8 |
| 5 (qbb96) | 2026-12-19 | dotsweep areas | Entry read back on after the run; no sweep, so Q5 and Q8 not tried: Track Humanoids had replaced Find Minerals (test fault: not checked) | Q5-Q8 |
| 6 (q7ba0) | 2026-12-19 | dotsweep areas | Q8 yes (arc in 4 of 4 control shots). Q5 yes (no arc in 6 of 6 with the switch). Q6 yes (entry back on, areas the same before and after). Q7 none. All 12 shots opened | Done. Not tried: in a fight (switch left alone), retail, turn-in "?" heard during a sweep |
| 7 (q5803) | 2026-12-19 | dotsweep fight | Q9 yes. Q10 yes, 3 of 3 shots opened, no arc; 3 pass, 0 errors. Step fight proven | Done. Not tried: retail, a fight starting mid-search |

## Reevaluation before run 4
- Broke: the ping step's own setup, twice. Run 2 (qd9cd) the quest reveals held the map up; run 3 (q8e5f) Nearby Dots was turned off to clear a held dot, and with it off the faded map shrinks, it never parks (Frames.lua SetEntryAlpha, ns.KeepMinimapFullSize).
- Unknown: Q11 only (is the found dot pinged from the parked map, is the ping drawn once the map is up). Also whether a Paladin's tracking reads as gathering (IsGatheringTrackingOn passed in all runs).
- Covers: the step keeps Nearby Dots on, passes dots over (devSkipDotsTill) until parked, then counts PingLocation calls on the next find and shoots the map just up and a moment later. Not covered: the player's other addons, retail.

| 8 (qc791) | 2026-12-20 | dotsweep ping | Q11 yes (map parked, dot found, 1 ping, ring seen in 2 of 2 shots) | Done. Runs 5-7 of this file (q2489 skipped: no wait reason; qd9cd: quest reveals held the map up; q8e5f: Nearby Dots turned off so the map shrank, never parked) were the step's own setup faults |

## Reevaluation before run 5
- Broke: run 8 (qc791) closed Q11 with ONE find, but the player's report is the repeat: worked once, never again. I called it answered too early.
- Unknown: Q12 (find 2 after a natural hold ends, find 3 after an ended one); whether the map parks again each time; whether the ping repeats.
- Covers: step ping now runs three finds in one stand, hold 2 waiting out cursor.FOR (~2 min), logging held alpha, parked-again time and PingLocation calls per find, a shot at each find. Not covered: walking away and back, other addons, retail.
| 9 (qc3ed) | 2026-12-20 | dotsweep ping | Q12 yes (3 finds, 3 pings, hold 2 ended by itself at 118.9 s) | Done. Not tried: walking away and back, treasure, other addons, retail |
| 10 (qe670) | 2026-12-21 | dotsweep areas | Box off in 6 of 6 searches, on after, areas drawn before and after | The look is NOT re-proven: no arc in the 4 control shots either (all 10 opened and diffed), so the clean shots show nothing. Why the control drew none: not known |
| 11 (qf95a) | 2026-12-21 | dotsweep areas, meant to be at the area's edge | Box off in 6 of 6, on after, areas unchanged | Inconclusive again: no arc in the 4 control shots (all 10 opened). Run from 29.9, 43.9, the same spot as run 10 (30.0, 43.9), well inside the area, so the edge was not tried |
