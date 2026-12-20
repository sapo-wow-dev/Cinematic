# Follow a row under the mouse: test ledger
Goal: a row set to Follow a row comes up when its leader does, the mouse included (a player's report, 2026-12-20).
Code: Frames.lua (tickTables.FollowUp), Tools/offline/followhovermatrix.lua, Dev/FollowRowTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Did a follower come up with its leader's mouseover before the fix? | both | NO | followhovermatrix on the old code |
| Q2 | Does it with the fix (hover, a group's event, Death Cam, chains, one way)? | both | yes offline | followhovermatrix, 20 cells |
| Q3 | On real action bars: up with the leader, faded without follow and with the mouse off? | forever | YES: 0.00 without follow, 1.00 following, both 0.00 with the mouse off | run 2 (q221c) |

## Plan tree
Q3 yes -> done. No -> the log's alphas and hover answers say which of the three steps broke.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q7a0f) | 2026-12-20 | followrow | none | the test asked for bar 6-8 or a side bar; a level 9 has none. Micro menu / bags now stand in |
| 2 (q221c) | 2026-12-20 | followrow | Q3: 9 pass, 0 errors, leader bar 2, follower bar 3 | nothing open. Not run: Retail in game, bar 6 itself (the level 9 has none) |
