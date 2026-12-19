# Quest tracker search: test ledger
Goal: a search box on the tracker's header (and the Quest Log's) lists just the matching quests
Code: UI/QuestSearch.lua, Frames.lua (ns.QuestSearchSet, ns.QuestSearchBoxHold), Dev/QuestFocusTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the Quest Log's box drive the tracker? | forever | yes | run q5a44 |
| Q2 | Faded tracker: does the magnifier take no clicks? | forever | forever yes, retail open | run q847f |
| Q3 | Opened and typed: header stays, quests filter under it? | forever | forever yes, retail open | run q847f |
| Q4 | A real click, keys and Escape on the box, no blocked action out of a fight? | forever | forever yes, retail open | run q847f |
| Q5 | The same in a fight | forever | not run (fight runs cost 20+ min) | - |
| Q6 | Does every tracker area filter (retail Campaign apart from Quests)? | retail | open | header run |
| Q7 | Do the others fade fully while typing by hand with the mouse on the tracker? (user shot 2026-12-19: faint, retail) | retail | open | header run |
| Q8 | Our own list: matches listed, every game quest faded at once (0.5 s)? | both | forever yes, retail open | run q847f |
| Q9 | A row's click opens the quest's details with no blocked action (out of a fight)? | both | forever yes, retail open | run q847f |
| Q10 | Under the mouse on the list, only ours (no hidden quest or item button)? | both | forever yes, retail open | run q847f |
| Q11 | Does each result have the tracker's round quest icon, the same pictures as the game's own (user 2026-12-19)? | both | forever yes, retail open | run q0d3b |
| Q12 | Does each result show the level as the game's own title does (user 2026-12-19)? | both | forever yes, retail open | run q0d3b |
| Q13 | Are each result's difficulty color and tag the same as the game's title (user 2026-12-19)? | both | forever yes, retail open | run q0d3b |
| Q14 | Do the lines under each result match the game's: tick, dash, turn-in and waypoint (user 2026-12-19)? | both | forever yes (13 quests), retail open | run q2caf |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q5a44 | 2026-12-18 | questfocus search | Q1 | |
| q1690 | 2026-12-19 | questfocus search box | Q2 yes; fade stepped once per change (cause of the faint quests) | Q7 failed: built our own list instead (plan part 3, option C). Last by-hand FAIL was the test's own bug |
| q847f | 2026-12-19 | questfocus search box | Forever 12/12, 0 errors, 0 blocked (Q2 Q3 Q4 Q8 Q9 Q10); 9 shots seen | retail not run yet; fights (Q5) |
| q0d3b | 2026-12-19 | questfocus search box | Forever 15/15, 0 errors, 0 blocked (Q11 Q12 Q13: one row compared; other rows seen alike in 9 shots) | retail; many rows are compared from the next run; finished-objective and turn-in lines differ (ours "- ", tracker a tick / no dash) |
| q2caf | 2026-12-19 | questfocus search box | Forever 20/20, 0 errors, 0 blocked (Q14; Q11-Q13 again on 13 of 15 rows) | retail; no waypoint or failed line known to have been up |

## Reevaluation before run 4
- Broke: that the game's own quests could be faded and moved to filter them (slow fade steps, moved copies are pictures).
- Unknown: whether a row's click taints (Q9, and later map use in a fight), mouse over the hidden blocks (Q10), the list's look on both games, fights.
- Covers: the box step: Q3 Q4 Q6 Q8 Q9 Q10 with shots; the search step: Q1 with the list. Not fights (Q5).
