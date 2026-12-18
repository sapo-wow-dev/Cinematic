# Screenshot rate: test ledger
Goal: take the test kit's screenshots faster and stop the test box blinking off for 2.7 s a shot (the user, 2026-12-18).
Code: Dev/TestKit.lua (Run:Shot, SHOT_BEFORE 1.5, SHOT_AFTER 1.2), Dev/ShotRateTest.lua, Tools/shotrate.py, Tools/offline/shotrate.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is 1.5 s a game limit? | forever | NO: our own constant SHOT_BEFORE (Dev/TestKit.lua:95) | code |
| Q2 | Do calls under 1 s apart each make a file? | forever | NO: files = distinct names, exactly (q4dec: gap 1.2/1.05/1.0 4 of 4; 0.8 4 of 4 by luck; 0.5 3 of 4; 0.25 2; 0.1 2). A gap of 1.0 or more cannot collide (real gaps 1.002 to 1.005 all distinct). Use 1.05. | run 1 q4dec |
| Q3 | How late does SCREENSHOT_SUCCEEDED come after the call? | forever | 330 to 1800 ms (about 650 to 850 at 1 s gaps; later the closer the calls); files' mtime 1 to 2 s after the call. NOT usable to know when the box may come back | run 1 q4dec |
| Q4 | How long must the box stay hidden to be out of the picture? | forever | the picture is taken within 0.03 s of the call: box shown in the SAME frame is IN the picture (B), shown 0.03 / 0.15 / 0.5 s later is NOT (C, D, E); hidden 0.1 s before the call was enough; the button row was not hidden in B-E and shows. Framerate 80. | run 1 q4dec, shots 142646..142652 opened |

## Plan tree
Q2 a gap of about 1.05 s gives a file per call -> r:Shot waits 1.05 after, not 1.2; a smaller gap gives files -> go to that gap.
Q4 same-frame show still hides it -> the box needs no long hide: hide, call, show in one go (no 1.5 s before, no 1.2 s after beyond the file-name second).
Q4 only 0.15 s or more works -> hide for that long. Then r:Shot keeps the box up when it does not overlap (overlap check) and uses the short hide otherwise.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-18 | /cine debug shotrate (q4dec) | Q2, Q3, Q4 | 2 FAIL verdicts were the test's: calls inside one second make one file and about one event; verdict changed to events >= distinct names, none failed |
| 2 | 2026-12-18 | namestylepage tabs colorbars (qeae7) | box out of the shots, 2 s per tab shot | 10 FAILs were the test's: it ran on the Size tab (stage hidden): Page() now picks the Look tab (why test-bug) |
| 3 | 2026-12-18 | namestylepage tabs colorbars (qf584) | 15 pass, 0 fail; shots 150000 and 150006 opened: no box, no queue panel, page settled, the tab picked shown | 12 of the 13 shots not opened by me; box timing on a slow frame rate not tried |

Settled: r:Shot hides the box 0.1 s before and after the call (3 frames at a low frame rate), calls 1.05 s apart; tab shots 2 s apart (was about 3.7 s).
