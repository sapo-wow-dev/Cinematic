# Plate debuff numbers: test ledger
Goal: know what shows the seconds left on a debuff of the player's on an enemy's plate (support case 2026-12-22).
Code: Plates/PlateLayout.lua (AuraLook, AuraNumbersShown), Plates/PlateQuickPage.lua ("Debuff numbers"), Dev/PlateDebuffNumbersTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a plate debuff of mine show the seconds with countdownForCooldowns 0? | forever | YES: the debuff and crowd icons both showed a number at 0 | run 1 (qd288) step 3 |
| Q2 | Does countdownForCooldowns 1 change the plate's numbers? | forever | NO: the debuff icon (run 1) and the crowd icon (run 2) showed the same at 0 and 1 | run 1 step 4, run 2 step 4 |
| Q3 | Does Cinematic's Debuff numbers off hide them (both CVar values)? | forever | YES: 0 icons showed a number, CVar 0 and 1 | run 1 step 4 |
| Q4 | Same with CineMode on? | forever | NO change: still showing on both icons, and after a refresh | run 2 step 6 |

## Plan tree
Q1 yes and Q2 no: the Blizzard option is not it; the reply drops it. Q2 yes: the reply keeps it. Q3 no: Debuff numbers does not do what its tip says (a bug, B-row). All four read in one run.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-22 | platenums (qd288) | Q1, Q3; Q2 and Q4 unclear | the cases after off: numbers off then on left the icons hidden (AuraLook returns early, nothing runs SetAura), so CineMode was not isolated; Q2 compared counts not icons; the aura API read errored on our taint |
| 2 | 2026-12-22 | platenums (qb72e) | Q2, Q4, Q5 | nothing: all settled |
| 3 | 2026-12-22 | platenums (qd78c) | the fix: Debuff numbers back on shows the numbers within 1.5 s (was 6.5 s) | nothing: all settled |
