# Daylight Polestar: test ledger
Goal: its box, Polestar's guide in it and the flyout tab fade as one, by the Polestar guide row
Code: Support/DaylightPolestar.lua, FrameGuess.lua (Add on a box holding a row's frame), Dev/DaylightPolestarSupportTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Box, guide and tab hide together and come back? | forever | YES, all three, twice (shots seen) | qfad2, q8a5c |
| Q2 | Hidden, does DaylightUI's own fade bring the box back? | forever | It did (over 30 writes a second: let be for 5 s). Fixed (noBackoff): NO, stays at 0 through 190 writes, twice | q8a5c, q0d85 |
| Q3 | Is the unnamed tab found (17 x 34, .icon) and does the mouse on it bring the box up? | forever | tab found YES; the mouse on the guide YES; on the tab YES | qfad2, q8a5c |
| Q4 | Guide back in Polestar's own window: still on its row, and again once docked? | forever | YES, both ways | qfad2 undock |
| Q5 | Add on a box holding one row's frame joins it | both | yes, offline | Tools/offline/heldjoin.lua |

## Plan tree
Q2 no (comes back) -> follow DaylightUI's fade area "Quests.tracker.polestar" instead of only hooking alpha. Q3 tab not found -> its size and fields are in the log's context line; find it by its anchor. Q4 off the row -> a scan on the guide's parent change.

## Not covered
Polestar's buttons inside the open flyout: rows of their own, by design. The mouse on them doesn't bring the box up.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q3b12) | 2026-12-28 | daylightpolestar | nothing: stopped at setup | All. The test's own fault: it turned on DaylightUI and Polestar but not DaylightUI_Quests (the tracker) or Polestar_Guides (+ the faction's pack), so no guide could open and the box had no place |
| 2 (qfad2) | 2026-12-28 | daylightpolestar | Q4, Q1 for box and guide, Q3 for the guide. 21/0/1, 0 errors | Tab and Q2. The test's own fault: ready() didn't ask for the docked buttons, so its setup was skipped and no flyout came; DaylightUI's fade was never made to move |
| 3 (q8a5c) | 2026-12-28 | daylightpolestar | Q1 and Q3 whole; Q2: a real bug. 15/2/0, 0 errors | Q2 after the fix |
| 4 (q0d85) | 2026-12-28 | daylightpolestar hide | Q2: stays hidden, let be 0 times. 12/0/0, 0 errors, shots seen | nothing |

## Reevaluation before run 4
- Broke: "our hook holds the box against DaylightUI's fade". The fight meter lets a row's frame be for 5 s past 30 writes a second, and that fade writes every frame. The line was in the support log of runs 1 and 2 already, unread.
- Unknown: whether the box, guide and tab all stay at 0 through that fade with the fix. Nothing else: Q1, Q3 and Q4 are proven.
- Covers: hide, both rounds (the fade made to move, writes counted, the frame that showed most named, the let-be count logged). Not covered, by design: Polestar's own buttons in the open flyout (rows of their own).
