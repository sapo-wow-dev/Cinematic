# Nameplates: the Enemies in yd fade skips kinds already shown (fix card)
Fix: the Enemies in ~30 yd fade looked at every enemy plate 5 times a second even when the Enemy NPCs and Enemy players rows already held those plates up whole, where it can add nothing (~0.02 ms a frame at rest, run qa976)
Found by: rest-loop review 2026-12-03 (user's idea: "if we already show enemies by their row, no need to check who's in range")
Code: Effects.lua: ns.plates.KindLevel (KindAlpha's formula, shared), ns.plates.NearUpdate, ns.plates.NearKindShown, ns.plates.NearCheckSkip, ns.plates.NearWake, ns.UpdatePlates (calls NearCheckSkip after the kinds' levels)
Clients: both
Base: d01e3789

## Before / after
- Before: in CineMode with the row on, each look (0.2 s) asked every enemy plate's yards, even for a kind whose own rows hold it at 1.
- After: a kind at 1 (in a fight: also shown in fights) isn't looked at; both: the loop sleeps (nearFrame hidden) till the plates' update sees one drop, then looks at once. An enemy inside whose kind was skipped starts at 1 (what the old code had), so nothing dips as its row fades out or a fight drops its kind (In combat unticked). While Your Target holds a plate down nothing is skipped (that plate sits below its kind; this row lifts it). Plates look the same; ns.perfOld.nearShown gives the old way.

## Who relies on the old behavior
- Players: none for the look (every low= cell unchanged).
- Other features: KindAlpha (same value through KindLevel), the plates' update (one call a pass: two table reads while nothing's skipped), the near loop's other sleeps (nearOff resets the skip flags; nearEmpty unchanged).
- Other addons: none.
- Tests that encode it: Tools/offline/platedistance.lua (passes), Dev/PerfTest.lua nearshown (in game q33eb: 5.0 -> 0.0 runs a second, 0.0044 -> 0 ms a frame).

## States (the matrix)
old (ns.perfOld.nearShown) yes/no, the Enemy NPCs row always/world/off, the Enemy players row always/world/off, phase rest / NPC row turned off / a fight starting.
Test: Tools/offline/nearshownmatrix.lua forever
Test: Tools/offline/nearshownmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| near-shown-gate | old=no npcs=always players=always phase=fight | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=always players=always phase=npcRowOff | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=always players=always phase=rest | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=always players=off phase=fight | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,5 low=1.00,1.00 |
| near-shown-gate | old=no npcs=always players=off phase=rest | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,5 low=1.00,1.00 |
| near-shown-gate | old=no npcs=always players=world phase=fight | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,5 low=1.00,1.00 |
| near-shown-gate | old=no npcs=always players=world phase=npcRowOff | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=always players=world phase=rest | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=off players=always phase=fight | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=off players=always phase=npcRowOff | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=off players=always phase=rest | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=off players=world phase=npcRowOff | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=off players=world phase=rest | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=world players=always phase=fight | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=world players=always phase=npcRowOff | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=world players=always phase=rest | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=world players=off phase=rest | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,5 low=1.00,1.00 |
| near-shown-gate | old=no npcs=world players=world phase=npcRowOff | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=5,0 low=1.00,1.00 |
| near-shown-gate | old=no npcs=world players=world phase=rest | loop=asleep asked=5,5 low=1.00,1.00 | loop=asleep asked=0,0 low=1.00,1.00 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only fewer yards questions; every cell's alpha (low=) is unchanged, and with the seed turned off the dip cells fail (0.51 mid-fade, 0.15 at a fight's start), so the no-dip is pinned. In game only: a kind dropping through something the plates' update doesn't run for at once (it runs on a fight, a target, a place change, or within 0.5 s).
