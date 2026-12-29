# DaylightUI scan cost: test ledger
Goal: Cinematic costs less beside DaylightUI: its bubble search walks only as something moved
Code: Support/DaylightUI.lua (BubbleCopies, ScanAreas), Dev/DaylightUISupportTest.lua (dlshow scan)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The bubble search, old against new, ms and KB a round, a bubble up? | forever | yes: 0.0804 to 0.0109 ms (86% less), 11.77 to 1.07 KB a round, 495 children (offline, 752: 0.051 to 0.005 ms) | run 1 |
| Q2 | Does the new way find a real new copy in one round? | forever | yes | run 1 |
| Q3 | What do the fade areas cost a round? | forever | 0.10 ms, 0 KB (49 frames, alone): under 0.2, ScanAreas left alone (offline, 93 frames: 0.10 ms) | run 1 |
| Q4 | ns.FillChildren against a new table on the real UIParent? | forever | 0.54 against 0.09 ms, but 2.7 against 11.7 KB a call (495 children) | run 1 |
| Q5 | Does a release search at all? | both | no: the dev copy only, just our addon tests read what it finds | offline, dlbubblesrelease.lua |

## Plan tree
Q1 no saving -> take the gate out. Q3 under 0.2 ms a round -> leave ScanAreas; over -> gate it by each list's count. Q4 as offline -> Frames.lua's two UIParent walks should use a new table too (another session's file).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qe57e) | 2026-12-28 | dlshow solo scan back, forever: 4 pass, errors 0, blocked 0 | Q1-Q4 | the fade areas in a real raid: this run was alone (offline only); a half-made copy: only DaylightUI's own error makes one (matrix only) |
