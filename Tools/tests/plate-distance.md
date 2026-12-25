# Smart rows within X yards: test ledger
Goal: any Smart row (Nameplate Style) limited to plates within / past X yards.
Plan: Tools/plate-distance-plan.md
Code: Core.lua (MarkRowSplit), Frames.lua (ns.UnitInBand, rings), Plates/PlateParts.lua (FittingRow), Options.lua (drawer)
Probe: Dev/PlateRingsProbe.lua, /cine debug platerings

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | CheckInteractDistance answers on plates out of a fight? | forever | yes, index 1/4 ~28 yd (target + plates) | rule forever.unit.checkinteractdistance; probe confirms per index |
| Q1 | same | retail | yes out of fights (index 2, 4) | rule retail.checkinteractdistance.blocked-in-combat |
| Q2 | CheckInteractDistance on plates in a fight? | forever | NO: plain on one enemy plate (run 1), but blocked 36 times in a later fight with a pet's plate up | qd5a0 / q472f (another session), rule forever.range.plates-in-combat |
| Q2 | same | retail | NO, blocked | rule retail.checkinteractdistance.blocked-in-combat |
| Q1 | (probe) | forever | YES on enemy and friendly plates, indexes 1-5 | run 2 |
| Q3 | Attack spell range on plates, out of a fight? | forever | YES plain on enemies (nil on friendly plates, as expected) | run 2 |
| Q5/Q6 | (helpful, warlock 12 has none with a range) | forever | open: needs a class with heals | a healer run, later |
| Q4 | Attack spell range on plates, in a fight? | forever | YES, plain (Fear 20, Shoot 30) | run 1 |
| Q3/Q4 | same | retail | in a fight: yes, ranged spell plain (target) | rule retail.spellrange.plain-in-combat; plates: run 1 |
| Q5/Q6 | Helpful spell range on friendly plates? | both | open | run 1 |
| Q7 | C_Item.IsItemInRange on plates, out of a fight? | forever | NO: nil on all plates for all 8 bag items. Items dropped (Forever) | run 2 |
| Q8 | same, in a fight | forever | NO: nil for all 8 bag items | run 1 |
| Q9 | Each interact index's yards | forever | 1 and 4: 20-30 (the ~28 ring, one answer); 2, 3, 5: always the same answer, under 20 (no spell under 20 on a warlock 12 to bound them below) | runs 1-2; lower bound: walk-in or a class with a short spell |
| Q10 | Spell rings nest? | forever | yes, 0 of 39 pairs broke | runs 1-2 |
| Q11 | Cost | forever | 0.006-0.008 ms per call; 15 checks on 2 plates 0.18 ms per pass | run 2 |
| Q10 | Spell rings nest (in 20 => in 30)? | both | open | run 1 step 2 |
| Q11 | Cost of a pass over 20 plates | both | open | run 1 step 2 |
| Q12 | Enemies in yd's enemy list kept from NAME_PLATE_UNIT_ADDED/_REMOVED, UNIT_FACTION and PLAYER_ENTERING_WORLD (audit 2026-12-05): does it match the plates worked out afresh every second (a miss = a side change with no event)? | forever | YES at rest: 8 checks, 0 missed, 0 kept wrongly, 3 enemy plates; list read 3 times for 3 plate events (old 39). A side change with no event (duel, mind control): not seen, open | qb270 |
| Q13 | Does any game event say an enemy plate crossed ~30 yd? | both | NO from the API docs: SPELL_RANGE_CHECK_UPDATE is the current target only (EnableSpellRangeCheck); UNIT_IN_RANGE_UPDATE is used by group frames (CompactUnitFrame), payload secret; plates not known. The yards stay on the 0.2 s look | Forever API docs 2026-12-05 |
| Q14 | How often ACTIONBAR_SLOT_CHANGED comes in play, with which slots (0 = every slot, Blizzard ActionButton.lua) | forever | at rest: 0 in 18 s (q3bf0), 0.1 a second (q4350); in play: open | perf nearlist |
| Q15 | Cost: the fade standing still and a yards ask after a slot event, old vs new | forever | slot event's ask: 1.068 -> 0.026 ms, 124 KB -> 0 a call (q3bf0, Ashenvale). The fade standing still with 3 enemy plates: 24.6 -> 4.9 runs a second, 0.0279 -> 0.0050 ms a frame, 5.08 -> 0.055 profiler KB (qb270). Offline: a look 0.56 KB, 46 game questions -> 0, 0 | perf nearlist |
| Q16 | Do items you don't own answer on mobs' plates (they do on a target: range-items.md)? Which yards? | forever | PARTLY: hostile mobs in the fight answered plain at 5 and 30 yd. None of the enemy-only items (5 to 40, range-items.md) was in the list: no attackable unit up while it looked (Ironforge) | run 14, q38a9 |
| Q17 | The same on friendly NPCs' and players' plates, out of a fight? | forever | YES: 5, 10, 15, 20, 30 yd (and 100). Players seen on both sides of each; the NPCs all stood past 30 yd, so only "no" seen. A few NPCs answer nothing (Greatfather Winter, event props). 25, 35, 40: no item found | run 14 |
| Q18 | Plain, nested, agreeing with your spells and the interact distances? | forever | YES: 0 of 19944 pairs broke; interact 28 sits between the 20 and 30 yd items on every unit | run 14 |
| Q19 | On enemy plates in a fight: plain, not blocked? (Friends never asked: the call is "nocombat" on retail) | forever | YES: 24 looks, 0 secret, 0 blocked; the 30 yd item agreed with the warlock's 30 yd spells 72 of 72 | run 14 step 7 |
| Q20 | Do plates really draw at nameplateMaxDistance 100, and does 20 hold? From you or the camera? | forever | 20 HOLDS for NPCs (all gone) but not players: 21 stayed past it. Players have their own, nameplatePlayerMaxDistance (25 took a crowd to 27, friendplates 2026-11-30). 40 / 60 / 100: taken, but the 40 plate cap was full, so furthest not seen | run 14 step 6 |
| Q21 | The plate's scale as the camera's distance, beside the items: a way round for friends if Q17 is no? | forever | Not needed for friends (Q17 yes). It is the camera's distance: off by up to the zoom (18.6) | run 14 |
| Q22 | Cost of one question on a plate | forever | 0.0052 ms calm, 0.0079 ms in the fight | run 14 |
| Q23 | Show within 15: does a friendly NPC's plate fade in as you cross 15 yd, and stay gone past it (CineMode)? | forever | YES: a friendly NPC crossed; 191 looks near shown, 71 far hidden, 0 wrong | run 15 |
| Q24 | Which steps answer on enemy plates out of a fight (Q16's rest: 10-25, 35, 40)? | forever | every step's item loads with its own range on both clients; still no mob crossed 10-25 or 35-40 on a plate (targets did, q05f4, q84a9) | run 16 |
| Q25 | Do both render settings take 40 through Cinematic, and come back? | forever | YES, both, 60 -> 40 -> 60 | run 15 |
| Q27 | Why did within 20 never differ from within 30 on friends (0 of 762 looks)? | forever | 20's item (21519) likely never trusted, so Arcane Intellect (30) answered; why it wasn't is NOT proven (one lost data reply fits). Now asked for again and never given up on: 20 no, 30 yes seen 130 times (Forever), 13 (retail) | runs 15, 16 |
| Q26 | The same on retail (does nameplatePlayerMaxDistance exist there?) | retail | YES: 38 near, 189 far, 0 wrong; every item loads; the setting exists and takes 40 | run 16 |

## Plan tree
- Q2 yes (Forever) -> interact rings in fights on Forever; no -> spells only in fights (like retail).
- Q3/Q4 no on Forever -> rings out of fights = interact only (11/28, + whatever Q9 finds); in fights none: rows with X fall back to "can't say" (fit no plate) and the drawer says so.
- Q7/Q8 yes -> an item ring list measured later (walk-in, AggroTest trick); no -> items dropped from the plan.
- Q9 gives the interact indexes' yards; if a bracket is wide, the walk-in test pins it (only then).
- Q10 broke -> pick rings per unit kind (enemy/friend) and log which.
- Q11 over ~0.3 ms per pass -> per-pass cache is a must, and fewer rings per X.

- Q16 yes -> one ladder for every plate: 5, 10, 15, 20, 25, 30, 35, 40 (retail 45 too), the same for every class; your spells only as the way round.
- Q17 yes -> friendly NPCs and players get the same ladder. No -> friends get ~10 and ~28 (interact), or the camera's distance (Q21).
- Q19 no -> enemies in fights by your spells, as today.
- Q20: plates past 46 yd seen -> the distance slider goes up to 100; not -> it stops where they stop.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 16 | 2026-12-25 | queue q55c4 platerange ladder (Forever mage 7 Stormwind; retail shaman 90 Silvermoon) | 10/10 on both: Q24 (items), Q26, Q27, the label whole | Shots: Show within stayed bright with the game's option off; dimmed since, offline check only |
| 15 | 2026-12-25 | queue qc10b platerange ladder (Forever, mage 7, Stormwind) | Q23, Q25; the three rows drawn like the mock but for one label | "Enemies in" read "Enemies..." and 20 = 30: the test only logged both, neither had a verdict. Both have now |
| 14 | 2026-12-25 | queue q38a9 platerings items render itemfight (Forever, warlock 16, Ironforge, then a fight outside) | Q17-Q19, Q22, most of Q20 | Q16: the test took a neutral you can't attack for a mob, and 40 friendly players filled the cap (its needs and verdict now ask for one you can attack). Left for the built feature's run: enemy steps on plates, an NPC crossing them, retail |
| 13a | 2026-12-05 | queue q3bf0 perf nearlist (Forever, Ashenvale) | slot event's ask 1.068 -> 0.026 ms, 124 KB -> 0 | no plate up: the enemy list never exercised; step now waits for enemy plates and fails unless the old way looked: qb270 |
| 13b | 2026-12-05 | queue qb270 perf nearlist (Forever, Ashenvale, 3 enemy plates) | Q12 yes at rest, Q15: fade 24.6 -> 4.9 runs/s, 0.0279 -> 0.0050 ms/frame; ask after slot event 1.127 -> 0.029 ms | side change without event (duel, mind control) and slot events in play: not met in this run |
| 1 | 2026-11-25 | queue q5e93 (Forever, warlock 12) | Q2 yes, Q4 yes, Q8 no; Q9 partly | step 2 waited for 3 plates (only 1 up; nameplateShowFriends doesn't exist on Forever, friendly plates are nameplateShowFriendlyNpcs/Players): fixed, waits for 1 and turns those on |
| 12 | 2026-11-25 | queue q76d2 (~30 yd, spell first; Forever) | ~30 = Shoot 30 in fights and out; 17/17 plates on the right row; drawer hint "30 yd" inside; fade eased | marks 0/17: CineMode was on (kit no longer forces it off) - test now turns it off for the Smart steps; "Within ~30 yards" and "Enemies within ~30 yd" cut short - now "Within ~30 yd" and "Enemies in ~30 yd"; a targeted mob counted as wrong - target left out; wandering mob: both ways also from the fade watch: run 13 q25e1 |
| 10 | 2026-11-25 | queue q44a9 (Forever) | FIGHT FIX PROVEN: a fight with a Smart row and Enemies in both on, 0 blocked actions, 30/30 plate asks answered by spells | fade step: both mobs past the warlock's 30 yd, no reach; now waits for one in reach: run 11 q313a (fight step proven) |
| 9 | 2026-11-25 | queue q772a (fade, Forever) | the plate eased in at 30 yd; 10/10 right | the mob walked in, nothing crossed at 28 and it read as a jump (test now picks short at the switch and judges only moves). Also: another session found 36 ADDON_ACTION_BLOCKED in one Forever fight from CheckInteractDistance on plates (qd5a0, q472f): Q2 is NO after all. Interact never asked in fights now; new step 5 fights with both on and fails on any block: run 10 |
| 7 | 2026-11-25 | queue qa2ae platerange step 4 (Forever) | Enemies within: 10/10, shown at 30 yd (5), hidden at 28 yd (5) on the same mob, by the row; box says 20 | the label's "yd" ran into the Always column's dot. Label now "Enemies in" (Why still says Enemies within), verdict yd ends before the row's grid; sampling proven: run 8 qa53e layout only |
| 6 | 2026-11-25 | queue q781d platerange step 4 nearby (Forever) | CineMode on; 9/9 enemy looks right (one enemy, past 20 yd: hidden) | "shown when near" never seen (no enemy within 20) and the yards box not in view (page opened scrolled away). Test now sets the row's yards past then short of the nearest enemy (both ways, no walking) and opens the page at plateNearbyYards (box given settingKey): run 7 qa2ae |
| 5 | 2026-11-25 | queue qc8fe platerange (Forever) | 13/13 PASS: 19/19 plates on the right row, marks drawn 19/19, hint "20 yd" inside the drawer (971 of 979), no dropdown cut short, retype to 24 keeps the look. Forever DONE | retail not run; a red glow on a red health bar is hard to see on the shot (look choice, not a bug) |
| 4 | 2026-11-25 | queue q7875 platerange (Forever) | 10 PASS: marks drawn on all 10 plates, rows right 10/10, yards box covers nothing | 2 FAIL: the "= 20 yd" hint ran 26 px past the drawer. Hint now "20 yd" (fight yards in the tip, * when they differ), box 30 wide, Type and Distance dropdowns 10 narrower, plus a no-dropdown-cut-short verdict: run 5 qc8fe |
| 3 | 2026-11-25 | queue q88d3 platerange (Forever) | 8/8 PASS: rows fit by distance (9/9), never both, 40 asks 0.155 ms, yards box + "= 20 yd" hint, typing 24 retypes with its look | marks not seen on the shots: the test left the rows' When unset (page said Never), and r:Overlaps' answer wasn't checked. Fixed in the test (When Always, mark drawn verdict, overlap + right-edge verdicts): run 4 q7875 |
| 2 | 2026-11-25 | queue q3874 (Forever, warlock 12, 2 plates) | Q1, Q3 yes; Q7 no; Q9 to brackets; Q10, Q11 | Q5/Q6 (no heals on this class), Q9 lower bound for 2/3/5, every retail question |

## Reevaluation before run 4
(The session's fourth: 16 in the table above.)
- Broke: qc10b passed 7 of 7 with two faults in its log: the "Enemies in" label cut, and within 20 answering as within 30. The offline check always had the items loaded, so the fallback never showed.
- Unknown: whether every step's item loads (friends and enemies, both clients), and whether 20 now differs from 30; the label whole in the game's font; retail's player render setting.
- Covers: the ladder step gives a verdict on every step's item for both kinds with its range and looks (no mob needed), on the label, and logs the steps each plate answers as you walk up; the same step on both clients.
