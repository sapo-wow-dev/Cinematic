# Invisible plates and the game's stacking: test ledger
Goal: a nameplate you can see stays over its mob, not pushed by plates CineMode keeps invisible, and doesn't jump as a fight starts
Code: Plates/PlateSleep.lua (Sleep, WakeAll), Effects.lua (ns.SetPlateAlpha, FORCED_PLATE_CVARS), Dev/PlateClickTest.lua (platestack)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a plate faded to alpha 0 push the shown ones? | forever | YES: the neighbor stays 50 px up (y 554) with the target's plate at alpha 0 | run 3 shot 8 |
| Q2 | Does one whose unit frame is hidden (asleep) push them? | forever | NO: it drops to its own spot (602, as with no stacking) | run 3 shot 9 |
| Q3 | Does SetStackingBoundsFrame with a 1 px box stop it? | forever | YES, as good as a hidden box (Q13) | run 4 shot 3 |
| Q4 | Is the call taken in a fight? | forever | taken without an error on 2 plates (both had lost their unit); its effect there open | run 1 step 2 |
| Q5 | Do the shown plates jump as a fight starts in CineMode? | forever | open: no two shots of run 5 can be compared (camera and mobs moved) | run 5 |
| Q6 | A plate's place on screen readable? | forever | NO, restricted | memory plate-screen-position (2026-11-20), so squares measured in the shots |
| Q7 | The same on retail | retail | not asked (Forever first) | |
| Q8 | What makes a plate stand ~430 px over the one under it in CineMode, ~50 px with it off? | forever | the quest mark's flash (Q11) | run 3 |
| Q9 | Does one box size on every plate put it right? | forever | YES: 602, with the old flash and with Quest Sense's light. As small as that the two bars overlap: a real one must be as big as the bar and name | run 3 shots 3, 6 |
| Q10 | Which of two plates moves? | forever | the target's stayed (y 532 in five shots, stacking on or off), the other rose ~50 px | run 1 shots 6, 7 |
| Q11 | Is it the quest mark's see-through flash, 512 across till its first flash? | forever | YES: 332 with it, 554 without, twice; it measures 512 x 512 | run 3 shots 2, 4 |
| Q12 | Does Quest Sense's answer (a 129 tall shaft, a 112 flash) lift plates while it's up? | forever | YES: 412 while it's up, 142 px over where it was | run 3 shot 5 |
| Q13 | Does a hidden box measure as nothing, or is the 1 px one needed? | forever | YES: a neighbor 94 px up came down to its own spot (y 469 to 563), the same with 1 px. The hidden box stands | run 4 shots 1, 2, 3 |
| Q14 | Does the fix keep plates still under Quest Sense's light? | forever | YES: two plates came down 240 and 107 px (323 to 563, 329 to 436), one still spaced from its neighbor as always | run 4 shots 4, 5 |
| Q15 | Is a box set in a fight obeyed, and taken back? | forever | PARTLY: the calls are taken in a fight, none blocked, no errors; that the plates then sit right is not measured | run 5 shots 8, 9, 11 |
| Q16 | Does a name-only plate come down to its unit with no room, and stop lifting others? | forever | YES: beside the target's whole plate it came down 36 px (square y 415 to 451), back up the old way, down again; the target's plate never moved. It then lies on that plate, its name behind the bar, so the whole plate no longer pushes it. That it stops lifting others: Q13 (the same hidden box) | run 7 shots 1 to 4 |

## Plan tree
- Q16 yes: done. No, the name stays lifted by the whole plate beside it: only its own push is gone, the plate beside it must be told too.
- Shot 2 drops from 1: the hidden box stands. Only shot 3 drops: Stack.way = "tiny". Neither: a fade ends in Hide() instead (Q2), as a fight starts too.
- Shot 7 or 8 moves against 6: the box is told too late or not obeyed as a fight starts; 9 to 11 say which.
- Q15 no: a plate that comes up in a fight keeps no box: give every one its own measure as the fight starts, and hide the unseen ones' frames instead.

## Reevaluation before run 4
- Broke: that invisible plates alone did it. The quest mark's flash was the big lift; the faded plates' push is the rest (~50 px).
- Unknown: whether a hidden box is nothing (Q13), Quest Sense's light with the fix (Q14), boxes in a fight (Q15), the jump as a fight starts (Q5).
- Covers: step 2 (calm) Q13, Q14; step 3 (one fight, 11 s, at a third enemy so the measured pair stays put) Q5, Q15, each way against the old one. Not covered: retail (the fix is off there); a plate that fades in by itself in a fight.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q1155 | 2026-12-26 | platestack | Q10; the 430 px plate seen in CineMode before the fight (shot 111232), 0 plates asleep | Q1-Q3: the plate that gets pushed was in the invisible group, never a marked one. Q4-Q5: the fight moved everything, the chosen plates were gone |
| 2 qd2af | 2026-12-26 | platestack | nothing: never got past its wait | the test's fault: it wanted 4 plates and two over 0.9 alpha, more than it asked for, and showed nothing of what was missing. Now two plates (one the target's), a line of what it sees, a Start now button |
| 3 q3bfd | 2026-12-26 | platestack | Q1, Q2, Q8, Q9, Q11, Q12. The FAIL is shot 1 alone: you were still walking in (Start now clicked with no target); shot 4 is the same state, standing still | Q5: a fight wasn't in it. From Q1 and Q2: hidden plates that come back faded as a fight starts push their neighbors ~50 px, not seen yet |
| 4 q7407 | 2026-12-26 | platestack | Q3, Q13, Q14 | Q5, Q15: you left the fight step for weaker mobs (level 45 pirates). The step now runs by itself, with any enemies, and asks for a spell that doesn't kill |
| 5 q666c | 2026-12-26 | platestack fight | Q15 in part | Q5, the rest of Q15: hands off can't be kept with level 45 pirates hitting you; the 6 FAILs are marked plates that left or changed mob, not the fix. The player's report is out of a fight, which run 4 measured |
| 6 qbbd5 | 2026-12-28 | platestack name | nothing on places; the game took the calls, no errors, none blocked | Q16: you were running in shots 1 and 3 and changed target after shot 1, so no two shots compare. The test's fault for going on: it now drops such a round and asks again, saying why |
| 7 q4362 | 2026-12-28 | platestack name | Q16 | in a fight (Q5, Q15) and a player's real minions not seen |
