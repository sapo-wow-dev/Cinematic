# Sleeping bag: test ledger
Goal: the Sleeping bag line shows every time you lie in a Cozy Sleeping Bag (Discord 2026-11-27: "sometimes shows up and sometimes doesn't")
Code: Visions/SleepingBag.lua, Visions/Cards.lua (CardAllowed), Dev/SleepBagTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does Learn() save Resting, or another buff new/refreshed in the 5 s after Unroll Bag? | forever | Resting (1331671, duration 0) in a quiet stay; a buff cast/refreshed in that window would still be taken (untested) | run 1 step 2 |
| Q2 | How many buffs are new/refreshed in that window (can a wrong one be taken)? | forever | 1 (Resting, +1.45 s) with nothing else cast | run 1 step 2 |
| Q3 | With the right ID, is the line up the whole stay below 3/3? | forever | YES: 172/172 checks, stacks at +56/+116/+176 s, faded 6 s after 3/3 | run 1 step 3 |
| Q4 | Already 3/3 when lying down: only 5 s of Fully rested? | forever | by code yes (FULL_HOLD), logged in step 1 | SleepingBag.lua:409 |
| Q5 | Does the row's Show in / CardAllowed say no anywhere here? | forever | may show true (Duskwood, CineMode off) | run 1 step 1 |
| Q6 | Align Left, Center, Right for the line itself: at that end of the top bar, beside a notch in the middle (a Mac player, 2026-12-11)? | forever | YES: 14-216, 593-795 (stand-in notch 841-994), 1619-1821 of 1835; changed while up, it moves | qeb22 |
| Q7 | Its Style tab: only the settings the line follows, laid out clear, its preview right? | forever | YES: Align, Scale, Font, Color, Outline, Shadow, none over another; the preview shows the line in the top bar | qeb22 |
| Q8 | A finished objective on the left with Left picked? | both | YES on forever (top_left; nothing picked: top_center); retail offline only, questdoneleftmatrix.lua | qeb22 |
| Q9 | A Chapter card's words beside a (stand-in) notch? | both | YES on forever (words and Warsong Gulch left of it, the line with them); a real Mac's notch not seen; retail offline only | qeb22 |
| Q10 | "Fully rested" stays up after getting up (2026-12-25)? | forever | Two causes reproduced offline, both fixed: another buff learned as Resting (sleepbagwolf.lua), and the read dropped as a fight ends (sleepbagfight.lua). Resting is 1331671 always now, nothing learned. Which one the user hit: not known, not seen in game since | offline |

## Plan tree
Q1 wrong buff or Q2 > 1 -> learn Resting by duration/name check, re-learn when the saved one never shows up in the bag; confirm run.
Q1 right and Q3 missed checks -> the state line shows which (wanted / allowed / unread); fix that.
All pass -> cause is the player's (3/3 already, Show in row, non-English): reply asks for /cine debug sleepbag.
Flight time bar (same thread): not in this test yet.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 3 | 2026-12-12 | queue qeb22 (cardevents bagalign) | Q6-Q9 YES: 12 PASS, 0 errors, 5 shots match | a real Mac's notch (none here) |
| 2 | 2026-12-01 | queue qcc42 (sleepbagtest, can start already in the bag) | Q4 YES: already 3/3 (2846 s left), learned Resting 1331671, "Fully rested" on screen, faded 5 s after 3/3; 6 PASS, 0 errors | the stay below 3/3 (started full) |
| 1 | 2026-11-29 | queue qc647 (sleepbagtest) | Q1-Q3, Q5: 7 PASS, 0 errors; not reproduced | the player's "sometimes" case: a buff cast in the window, a non-English client, or their Show in row; needs their /cine debug sleepbag |
