# Left list section-end mark: test ledger
Goal: a subtle mark under the last drawn line of the section the page shown is in (look E: spine to 6 past the longest name, fading right).
Code: Options.lua (menu.EndLineOf, menu.PaintEnd, the paint loop), Dev/ListFoldTest.lua step sectionend, Tools/offline/listguides.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | One mark under the last drawn line (Scripts), on the real list? | forever | YES | run q1e90 (shot opened) |
| Q2 | None with no section open (Profiles)? | forever | YES | run q0a4b |
| Q3 | Look E: ends 6 past the longest name, short of the list's edge, on the real list? | forever | open | this run |

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| qc809 | 2026-12-18 | listfold sectionend | test expected Auto Cams; mark under Scripts (test bug) | - |
| q1e90 | 2026-12-18 | listfold sectionend | Q1 | Profiles half skipped: Find() not run alone (test bug) |
| q0a4b | 2026-12-18 | listfold sectionend | Q2 | - |

## Reevaluation before run 4
- Broke: nothing in the code: runs 2 and 3 were test bugs (expected line; lines not found when run alone). Run 4 is the user's change of look (A to E), which changes the mark's length.
- Unknown: the mark's real length against the longest name (Q3); how the shot reads at the real list; the gamepad list and Retail (not run, said so).
- Covers: the step logs the mark's left and right and the longest name's edge and fails if the right is not within 1.5 of edge + 6 or reaches the line's right edge; the shot shows how it reads. Gamepad and Retail are not covered: they stay named as not run.
