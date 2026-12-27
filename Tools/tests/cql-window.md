# CQL window: test ledger
Goal: the rule editor in the settings pages' look (480 x 650, the rule as chips).
Code: UI/RuleEditor.lua. Test: Dev/MouseWordsTest.lua (editor, cqlchips, camerabuttons), rehearsed by Tools/offline/cqlwindowtest.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Chips, x, Undo, CQL, the ... menu, closing work? | forever | yes | run 1 cqlchips |
| Q2 | cam_flight / cam_idle named, lit, taken out by a click? | forever | yes | run 1 cqlchips |
| Q3 | Every category fits, no word cut? | forever | yes | run 1 editor |
| Q4 | Captions whole and clear of the words? | forever | yes (run 1 no, "Spell ra..."; fixed) | run 2 |
| Q5 | Suggestions go when the rule changes another way? | forever | yes (run 1 no; fixed) | run 2 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-27 | mousewords editor cqlchips camerabuttons (q172e) | Q1 to Q3 | Q4, Q5: faults it found |
| 2 | 2026-12-27 | mousewords editor (qd614) | Q4, Q5: 36/36 | nothing |
