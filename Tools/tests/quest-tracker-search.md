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
| Q16 | A listed quest under the mouse lights as the tracker's does (lines and dashes white; green title unchanged) | both | open | player's screenshots + Block.lua UpdateHighlight |
| Q17 | The QoL tab: three boxes, sub options greyed with the main one off, nothing overlapping | both | open | user's plan 2026-12-19 |
| Q18 | Keep open off: box left with text, the tracker fades, the faded list and box take no clicks; ticked again it comes up | both | open | user's plan 2026-12-19 |
| Q20 | Does a search keep the tracker's background at the player's opacity, ending under the last match (user shots 2026-12-20)? | forever | forever yes (offline both), retail open | run qbc2b |
| Q21 | Text size 20: are our rows the tracker's size? | forever | yes, retail open | run qbc2b |
| Q22 | questPOI off: no round icons, as the tracker (Blizzard_ObjectiveTrackerManager CanShowPOIs) | both | offline yes; not set in game (a CVar write from us would taint) | source + offline |
| Q23 | Gamepad UI on: background behind the search list, and a real click on a row still opens its details? | forever | yes: background at the tracker's opacity (0.61); click: Quest Log opened for a match with no tracker block, 0 blocked | runs q5f3e, q48f6 |
| Q24 | Include untracked quests (questSearchAll, on by default): a quest of the log you aren't tracking is listed under a Not tracked line, tracked ones first, not with the box off; the QoL tab's four boxes grey right, nothing over them | forever | offline yes (both clients, 5 checks); in game yes (listed under Not tracked, gone with the option off) | run qa03f |
| Q25 | Does a click on an untracked row open its details (QuestMapFrame_OpenToQuestDetails with no watch)? Gamepad: only the Quest Log button (no block) | forever | open, a hand click (not in this run: hands off) | later |
| Q26 | Other quests section (questOthers, off by default; Layout A, the user 2026-12-20): a card under the tracker's own, header with a count and a +/- fold, one name per untracked quest; on screen, under the tracker, not over it; folds; Start collapsed; gone with the switch off or a search list up | forever | offline yes (both clients, 18 checks); in game yes: under where the quests end (frame bottom is NOT the content's end: found from the tracker's modules), clear of the bars (beside the tracker when no room under it), folds, Start collapsed, off = gone; shots seen | runs q8658 qa0b5 qc9f5 |
| Q28 | Do our search rows and the Other quests rows look like the game's blocks (names' x, gaps, lines)? | forever | open: probe qf610 measured the drift, constants and left edge changed to match, verdicts wait for the next run | run qf610 |
| Q27 | The QoL tab's six boxes (Other quests in quest tracker, Start collapsed under it) grey right in all three states, nothing over them | forever | offline Menu Lab 0 new; in game yes (3 states, shots seen) | run qa03f |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q5a44 | 2026-12-18 | questfocus search | Q1 | |
| q1690 | 2026-12-19 | questfocus search box | Q2 yes; fade stepped once per change (cause of the faint quests) | Q7 failed: built our own list instead (plan part 3, option C). Last by-hand FAIL was the test's own bug |
| q847f | 2026-12-19 | questfocus search box | Forever 12/12, 0 errors, 0 blocked (Q2 Q3 Q4 Q8 Q9 Q10); 9 shots seen | retail not run yet; fights (Q5) |
| q0d3b | 2026-12-19 | questfocus search box | Forever 15/15, 0 errors, 0 blocked (Q11 Q12 Q13: one row compared; other rows seen alike in 9 shots) | retail; many rows are compared from the next run; finished-objective and turn-in lines differ (ours "- ", tracker a tick / no dash) |
| q2caf | 2026-12-19 | questfocus search box | Forever 20/20, 0 errors, 0 blocked (Q14; Q11-Q13 again on 13 of 15 rows) | retail; no waypoint or failed line known to have been up |
| q847f | 2026-12-19 | questfocus search box | Retail 21/21, 0 errors, 0 blocked (Q3 Q4 Q6 Q8-Q14; Campaign and Quests areas); 10 shots seen | shots showed our titles bigger than the tracker's (header font; fixed, the next run compares sizes). Order of matches differs from the tracker's; waypoint and failed lines, fights |
| q25bf | 2026-12-19 | questfocus search box | Forever 22/22, 0 errors, 0 blocked (Q15: titles 12 of 12 the tracker's size); shots seen | retail not run yet |
| q1d1c | 2026-12-19 | questfocus search box | Forever 23/23, 0 errors, 0 blocked (Q16: the quest under the mouse lit white); run shots seen | retail not run: entry replaced by the run with the QoL tab (menu step, Keep open off) |
| qbb29 | 2026-12-19 | questfocus search box menu | Forever 27/27, 0 errors, 0 blocked (Q16 hover, Q17 QoL tab, Q18 Keep open off); shots seen; retail 28/28, 0 errors, 0 blocked, 13 shots seen | done on both games |
| q1923 | 2026-12-19 | questpad | Forever 1/1, 0 errors, 0 blocked (Q19: a real click on a listed quest with the gamepad UI on opens its details, nothing blocked); shot seen | done |
| qbc2b | 2026-12-20 | questfocus look | Forever 2/2, 0 errors, 0 blocked (Q20 Q21); 3 shots seen | retail not run |
| q5f3e | 2026-12-20 | questpad | Forever 1/2: click with gamepad UI on, 0 blocked; background FAIL: the tracker's opacity was off and the test did not read it | rerun with the opacity read |
| q48f6 | 2026-12-20 | questpad | Forever 1/1, 0 errors: background matches the tracker's 0.61 (Q23); shot seen | done |
| qa03f | 2026-12-20 | questfocus menu all others | Forever 9/9, 0 errors in the test (Q24: untracked listed under Not tracked, gone with it off; Q27: six boxes, greys right, 3 states, shots seen). Q26 only half: the section was up, 16 under the tracker, folds, Start collapsed, switch off, but both shots showed nothing (CineMode on faded the tracker and the section): the step now runs with CineMode off and checks the alpha. 3 errors from the wheelpad test (another session) sent to its session | others again |
| q8658 qa0b5 qc9f5 | 2026-12-20 | questfocus others (x3) | Forever 5/5 each, 0 errors. q8658: 3 of 13 rows ran under the bars (gryphon cut the names); qa0b5: the section beside the tracker (its frame is taller than its quests); qc9f5: under the quests, 16 under their end, shots seen (Q26) | retail not run |
| qf610 | 2026-12-20 | questfocus match (probe) | Forever 1/1, 0 errors. The game's block: its name 0 and its icon -27 from its left, first line 16 under the name (4 gap), blocks 10 apart, lines at 9 in. Ours: lines 2 under the name, rows 9 apart, names about 9 px right of the game's; Other quests rows were names only, 4 apart (Q28). Shots seen | confirm run with verdicts |

## Reevaluation before run 4
- Broke: that the game's own quests could be faded and moved to filter them (slow fade steps, moved copies are pictures).
- Unknown: whether a row's click taints (Q9, and later map use in a fight), mouse over the hidden blocks (Q10), the list's look on both games, fights.
- Covers: the box step: Q3 Q4 Q6 Q8 Q9 Q10 with shots; the search step: Q1 with the list. Not fights (Q5).

## Reevaluation before run 10
- Broke: Other quests rows were built name-only and 4 apart, from a mock, never compared with the game's blocks; the search list had the same small drift (rows 9 apart, lines 2 under the name, names 9 px right). Run 9 (the probe) measured them.
- Unknown: whether the new constants (blocks 10 apart, lines 4 apart) and the left edge read from a live game block make the list's and the section's names start where the game's do; the gap between two lines of one quest (the game's: no quest with two lines was in the first four blocks; the probe now reads all seven); how a log of 40 quests looks (offline: 17 rows with lines, "+23"; the cut is unsolved).
- Covers: questfocus match now has verdicts: names start at the game's x (list and Other quests), gap between quests, name to first line, Other rows have lines; the line to line gap is logged. The 40-quest case is offline only (a game character can't hold 40 here).

## Reevaluation before run 7
- Broke: every run had the gamepad UI off (the test said gamepad = false), so a row's click was never tried with it on; there our call to open the quest is blocked (the user, 2026-12-19, 10:29).
- Unknown: whether the secure button over a row, clicking the tracker's HeaderButton, opens the details with nothing blocked (during and after); whether a real hover puts that button up in CineMode. A quest with no block (the Quest Log button) is offline only.
- Covers: /cine debug questpad (gamepad = true, Forever): the real hover and click, the map closed by the player, a few steps, blocked lines counted.

