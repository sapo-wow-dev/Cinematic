# Profiler page: test ledger
Goal: a recording that ends with the page open can be scrolled to its last row
Code: ProfilerPage.lua (the page's once-a-second look); card Tools/audits/2026-12-27-profiler-page-fit.md
Test: /cine debug profilerbox scroll (Dev/ProfilerBoxTest.lua); offline Tools/offline/profilerboxscroll.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A recording ends with the page open: is its last row in view, scrolled to the end? | forever | YES, 37 above the view's bottom (log and shot) | run 1 |
| Q2 | Does the page's height take the last row in? | forever | YES, height 1138, the row ends 1108 down | run 1 |
| Q3 | Without the fix, did the game's own scroll range take the rows in anyway? | forever | YES: height put back to 528, it scrolls by 577 and the row needs 555. Players could reach it before the fix | run 1 |

## Plan tree
Q1 yes, Q2 yes -> done. Q1 no -> run 1's log has the height, the range, the row's depth and the view: enough to fix it.
Q3 yes -> the fix only corrects the height; note it on the card. Q3 no -> the bug was real for players.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qa72e) | 2026-12-27 | profilerbox scroll | Q1, Q2, Q3: 8 pass, 0 fail, no errors | nothing |
