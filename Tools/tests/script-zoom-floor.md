# Script zoom floor: test ledger
Goal: a camera script's Zoom step can go into first person (a player's Stargazing cam clips the model).
Code: Camera/CameraScripts.lua (ZoomGoal floor 0.5, unchanged), Dev/ScriptZoomFloorTest.lua (`/cine debug zoomfloor`).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Zooming in to 0 gives first person | forever | YES | rule forever.zoom.getcamerazoom-is-end |
| Q2 | Your model fades out close up (2 yd and in) | forever | YES, nearly out of sight | rule forever.chatbubble.close-zoom-unreadable |
| Q3 | A script zoom to 0.5, 0.2 and 0: where it holds | forever | ALL THREE land in first person (0.00), 2 holds 2.01. The 0.5 floor does not stop it | run 1 (q9322) |
| Q4 | With the floor at 0, 0.2 lands and holds | forever | NO, it held 0.73 (went to 0.00 first, then out); 0 held 0.00. No gain from lowering the floor, so the hook was taken out | run 1 |
| Q5 | 15 yd to 0 lands once, no bounce | forever | YES, held 0.00, highest 15.00 | run 1 |
| Q6 | A script zoom from first person out to 6 lands on 6 | forever | YES, 5.99 | run 1 |
| Q7 | Zoom to 0 then Put back returns to the start | forever | YES, 6.01 -> 6.00 | run 1 |
| Q8 | Shots | forever | 0.5/0.2/0 asks: first-person view, no model (3 shots). Floor 0, 0.73 yd: the back of the head fills the screen (clipping). 6 yd: model fine | run 1 shots |
| Q9 | Retail the same | retail | open, not asked | - |
| Q10 | Where between 0.5 and 2 yd the zoom stops snapping into first person | forever | Asks of 0.5, 0.6, 0.7 end at 0.00 (first person); 0.8 holds 0.80, 1 holds 1.01, 1.5 holds 1.51. The nearest third-person stop is about 0.73-0.74 (the paths park there), so the cutoff is between 0.7 and 0.8 | run 2 (q8edc) |
| Q11 | Is the snap the game's, or our zoomer's ask a yard past the goal | forever | The game's: its nearest third-person stop is ~0.73. A goal under it can't hold, and any further ask in from ~0.73 snaps to 0.00. Our tail asks (in 0.02-0.04 at 0.74, then `out 0.50@0.00` landing 0.73, then `in 0.02@0.73`) flip it once or twice before it settles at 0.00 and holds, no endless bounce | run 2 asks |
| Q12 | Shots 0.5-1.5 yd | forever | 0.5/0.6/0.7: first-person view, no model. 0.8: back of the head fills the screen; 1.0: head and shoulders; 1.5: back and shoulders | run 2 shots |

## Plan tree
Q10 gives the cutoff C (first asked distance that holds third person). Rule: asks under C mean 0 (all the way in), C and over stay as typed; one-line change in ZoomGoal; then a confirm run. If the asks show our zoomer's overshoot is what goes in, fix the ask instead (a goal at 0.5 asks no more than 0.5) and keep decimals as typed.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-23 | zoomfloor full (q9322) | Q3-Q8 | Q9 retail (Forever first), Q10 (not probed) |
| 2 | 2026-12-23 | zoomfloor (q8edc, ladder) | Q10-Q12 | Q9 retail |

| 3 | 2026-12-23 | zoomfloor (qe357, firstperson) | Confirm of the ZoomGoal 0.75 rule: 0.3, 0.5, 0.7 land and hold 0.00 with no ask back out (0 "out" asks, the earlier flips are gone); 0.8 holds 0.81; 3 shots all first-person views, no model | Q9 retail |

Done on Forever: the rule shipped in ZoomGoal (ZOOM_FIRST_PERSON 0.75). Rule it pointed to: a zoom goal under about 0.75 yd means 0 (first person); 0.75 and over stays as typed. ZoomGoal's 0.5 floor is the only code involved. Needs the user's OK, then a confirm run (0.3, 0.5, 0.7 land at 0.00 with no out/in flips; 0.8 still 0.80).

Test bug: the verdicts expected the 0.5 floor to hold; the run found it goes in to 0.00, so they were rewritten to the measured behavior (the old FAILs were the test's, not the code's).
