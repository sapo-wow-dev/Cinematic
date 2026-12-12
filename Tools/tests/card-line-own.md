# A card takes only its own line: test ledger
Goal: a quest count, Discovered line or error our card shows is never up in the game's text too, and another line showing there stays.
Code: Visions/CardMoments.lua (Take); Dev/CardEventsTest.lua linetake, Dev/ZoneCardTest.lua keeps; offline cardlineclearmatrix.lua, cardlinetake.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Are the game's lines among UIErrorsFrame:GetRegions() the moment AddMessage returns, and by GetFontStringByID? | forever | NO, neither: not there as AddMessage returns; among the regions by 0.3 s. Which frame: Q6 | run 1 (q244d) |
| Q2 | Does SetText("") on one leave the other up, and where it was? | forever | YES: gone in the shots 2 s on, the other line up in its place | run 3 (q91d1) |
| Q3 | Error then count: our card, yellow gone, red kept? Two counts at once, a line with no kind? | forever | run 1: NO with the first build (looked too early; the yellow line stayed, shot). Second build: YES, all three | run 3 (q91d1) |
| Q4 | Error messages' card, letterbox up, a yellow line before it: the yellow stays, the red gone? | forever | run 1: the same NO. Second build: YES | run 3 (q91d1) |
| Q5 | Discovered after another line: its line gone, the other kept? | forever | run 2: the other kept, its own line stayed (first build). Second build: YES | run 4 (qa603) |
| Q6 | How many frames after it's written is a line up, and does the blanked one ever show beside our card? | forever | Up from the next frame (0.03 s); readable for 1 frame of 13 before it was blanked, so at most one frame on screen | run 3 (q91d1) |
| Q7 | If blanked words come back: does alpha 0 or Hide hold instead? | forever | both hold 1 s on; not needed | run 3 (q91d1) |

## Plan tree
Q1 regions yes, Q2 yes -> done. Q1 by kind only -> already the fallback; lines with no kind need another way (logged). Neither at once but a frame later -> blank on the next frame. Q2 moves the red line -> judge by the shot.
Retail: the same code and frame, offline only; not run.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-11 | cardevents 20 (q244d, Forever) | Q1. 5 PASS, 5 FAIL, no errors | Q2-Q4: the build and the test both read the line as it was written, before the game had put it up; the offline stand-in had it at once, so both passed there. Now the stand-ins put it up a frame later |
| 2 | 2026-12-11 | zonecard 13 (q63db, Forever) | the line before kept; Discovered's own line stayed (2 PASS, 1 FAIL) | Q5: the same cause |

## Reevaluation before run 4
(Runs 3 and 4 are queued together: one /reload.)
- Broke: "a line can be read the moment AddMessage returns". The game puts it up later, so the first build never found it.
- Unknown: how many frames later (Q6); whether blanked words stay gone till the line's time is over (Q2); whether alpha or Hide would hold if not (Q7); each card's line gone and the other kept with the second build (Q3, Q4, Q5).
- Covers: run 3 (cardevents linetake) watches every frame for Q6, reads the three ways at 0.3 s and 1 s for Q2 and Q7, then Q3 and Q4 with our cards; run 4 (zonecard keeps) Q5. Not covered: a real kill in a fight (the same AddMessage and frame) and retail.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 3 | 2026-12-11 | cardevents 20 (q91d1, Forever) | Q2, Q3, Q4, Q6, Q7: 10 PASS, 2 FAIL, no errors; both shots match | both FAILs the test's: it wrote 5 lines, the frame holds 3, the first two were pushed out. Step cut to 2 lines, the stand-in holds 3 |
| 4 | 2026-12-11 | zonecard 13 (qa603, Forever) | Q5: 3 PASS, no errors, shot matches | none. Not run in game: a real kill in a fight, retail |
