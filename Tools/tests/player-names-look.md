# Players' names, color and size: test ledger
Goal: why some players keep the game's name look in CineMode, and why sizes still change with distance after a reset or with Name Style off
Code: Plates/NamePage.lua (ROWS.size, Record, ColorWrites), Plates/NameRowLook.lua (Resolve, KindRow), Plates/PlateParts.lua (Solve, DrawName), Effects.lua (ns.plates.FarStep, FarWanted)
Report (2026-12-28, client and version not given): distance and size can't be turned off; they stay after Reset page, the page off and a reload; colors reach some players, others look like Blizzard's.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a color on Friendly players reach all their names we draw? | both | by code YES, but recent allies keep their own light blue | NameRowLook.lua Resolve, ROW_DEFAULTS |
| Q2 | In a crowd, is any name of ours another color? Who has the game's name? | forever | No name of ours was another color (39 of 39, 40 of 40). Players without a plate have the game's blue name, close ones too, huge near and tiny far; who has a plate changes | q2a54, all 5 shots |
| Q3 | Does a longer nameplate distance bring more players under our look, with the 40 plate cap? | forever | NO in a crowd: 40 plates at 60 yd and at 100. Fewer yards should help near players (25 yd took a crowd to 27 plates, q38a9): not tested with colors | q2a54 reach |
| Q4 | What does Reset page give for Far names? | both | 67% (far names still smaller) | Core.lua DEFAULTS.plateNameFarStep, NamePage.lua Record |
| Q5 | At Far names 100%, are near and far names one size? | forever | YES: 20 and 20 px; at 67%: 20 and 14 px | q2a54 sizes |
| Q6 | With Name Style off, do names still change size with distance? | forever | not seen here: 19 to 21 px, near and far, but this character's own nameplateMinScale is 1 (the game's default is 0.8). Players with no plate still change with distance | q2a54 sizes |
| Q7 | Hide Blizzard's player names on: are the game's names gone, ours still drawn, and yours back with CineMode or the switch off? | forever | YES; every state offline: nevernamesmatrix, 864 a client | run 5 (qf6d4) |

## Plan tree
Q2 none in another color -> the rest are players with no nameplate (past 40 yd, over the ~40 cap, unflagged enemies): the game's own names. Some in another color -> the log names the row: a bug, fix there.
Q3 more -> Render: Players up is the workaround for color. No change (the cap) -> say it's a game limit.
Q5 same -> Far names 100% is the answer for sizes. Not the same -> a bug in Solve or the measure.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q2a54) | 2026-12-28 | /cine debug playernames | Q2, Q3, Q5 (3 pass, no errors) | Q6 at the game's default plate scale: the test kept this character's own. Retail: not run |
| 2 (qf0d9) | 2026-12-28 | /cine debug playernames | nothing: stopped after 11 s | the test's fault: it waited for a city crowd before any check, and the character was in Elwynn. Now split: "hide" runs anywhere, "street" alone needs the crowd |
| 4 (q51d1) | 2026-12-28 | /cine debug playernames | Q7 in part: switch off, the game's setting is 1; the switch is there with + More open | the test's fault: r:Overlaps got the label's words, not its frame, a Lua error in game that offline skipped. The kit now refuses words offline too, and "hide" plays whole offline (it was marked gameOnly without need) |
| 5 (qf6d4) | 2026-12-28 | /cine debug playernames | Q7 YES (16 pass, no errors, 3 shots opened): Stormwind, 31 of our names before and after, no blue name left | Retail: only offline. Q6 at the default plate scale |

## Reevaluation before run 4
- Broke: run qf0d9 assumed the player stands in a city; every check sat behind the crowd wait, though the setting, the page and CineMode on and off need no players.
- Unknown: Q7 in three parts: the game's setting goes to 0 and back in the real game; the switch shows on + More, covers nothing and answers a click; in a crowd the blue names go and ours stay. Not asked: retail, Q6 at the default plate scale.
- Covers: hide answers the first two anywhere; street the third, only in a crowd (skipped elsewhere, then it stays open and is said so).
