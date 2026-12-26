# Invisible plates and the game's stacking: test ledger
Goal: a nameplate you can see stays over its mob, not pushed by plates CineMode keeps invisible, and doesn't jump as a fight starts
Code: Plates/PlateSleep.lua (Sleep, WakeAll), Effects.lua (ns.SetPlateAlpha, FORCED_PLATE_CVARS), Dev/PlateClickTest.lua (platestack)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a plate faded to alpha 0 push the shown ones? | forever | YES: the neighbor stays 50 px up (y 554) with the target's plate at alpha 0 | run 3 shot 8 |
| Q2 | Does one whose unit frame is hidden (asleep) push them? | forever | NO: it drops to its own spot (602, as with no stacking) | run 3 shot 9 |
| Q3 | Does SetStackingBoundsFrame with a 1 px box stop it? | forever | a 1 px box not tried; a 130 x 34 one is obeyed (Q9) | run 3 shots 3, 6 |
| Q4 | Is the call taken in a fight? | forever | taken without an error on 2 plates (both had lost their unit); its effect there open | run 1 step 2 |
| Q5 | Do the shown plates jump as a fight starts in CineMode? | forever | open: you and the mobs moved | the confirm run, once Q8 is known |
| Q6 | A plate's place on screen readable? | forever | NO, restricted | memory plate-screen-position (2026-11-20), so squares measured in the shots |
| Q7 | The same on retail | retail | not asked (Forever first) | |
| Q8 | What makes a plate stand ~430 px over the one under it in CineMode, ~50 px with it off? | forever | the quest mark's flash (Q11) | run 3 |
| Q9 | Does one box size on every plate put it right? | forever | YES: 602, with the old flash and with Quest Sense's light. As small as that the two bars overlap: a real one must be as big as the bar and name | run 3 shots 3, 6 |
| Q10 | Which of two plates moves? | forever | the target's stayed (y 532 in five shots, stacking on or off), the other rose ~50 px | run 1 shots 6, 7 |
| Q11 | Is it the quest mark's see-through flash, 512 across till its first flash? | forever | YES: 332 with it, 554 without, twice; it measures 512 x 512 | run 3 shots 2, 4 |
| Q12 | Does Quest Sense's answer (a 129 tall shaft, a 112 flash) lift plates while it's up? | forever | YES: 412 while it's up, 142 px over where it was | run 3 shot 5 |

## Plan tree
- Shot 2 lifts, 1 and 4 don't: Q11 yes, the fix stands; commit.
- Shot 5 lifts: Quest Sense's light needs the box (if shot 6 puts it right, Q9) or a place off the plate.
- Shot 1 still lifts: something else as well; shot 7 (nothing of ours) and the size lines say whether it's ours.
- Shots 8, 9 against 1: Q1, Q2. Shot 10: where plates stand with no stacking at all.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q1155 | 2026-12-26 | platestack | Q10; the 430 px plate seen in CineMode before the fight (shot 111232), 0 plates asleep | Q1-Q3: the plate that gets pushed was in the invisible group, never a marked one. Q4-Q5: the fight moved everything, the chosen plates were gone |
| 2 qd2af | 2026-12-26 | platestack | nothing: never got past its wait | the test's fault: it wanted 4 plates and two over 0.9 alpha, more than it asked for, and showed nothing of what was missing. Now two plates (one the target's), a line of what it sees, a Start now button |
| 3 q3bfd | 2026-12-26 | platestack | Q1, Q2, Q8, Q9, Q11, Q12. The FAIL is shot 1 alone: you were still walking in (Start now clicked with no target); shot 4 is the same state, standing still | Q5: a fight wasn't in it. From Q1 and Q2: hidden plates that come back faded as a fight starts push their neighbors ~50 px, not seen yet |
