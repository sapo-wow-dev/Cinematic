# Nameplates > Style, one page: test ledger
Goal: the plate is the menu: pick a part, see its few settings, and what you pick shows on your real nameplates.
Code: Plates/PlatePage.lua, PlatePageMore.lua, PlateTypes.lua, PlateParts.lua, PlateLayout.lua, PlateQuickPage.lua. Plan: Tools/plate-is-the-menu-plan.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every control changes a setting, both ways, and Undo puts it back | both | yes | offline, platepage.lua |
| Q2 | Existing players' plates look the same | both | yes, 130 cells each (forever's 52 again after run 2's fixes) | offline, plateonepagematrix.lua against HEAD |
| Q3 | Every view fits, names and controls apart, in the game's letters | forever | yes, 37 views | q2b46 |
| Q4 | Theme pictures, the plate and the grid's Back look right | forever | pictures: the numbers followed your setting, not the theme (fixed, pinned in platepage.lua); right in q2b46; the grid's Back works | q5557, q2b46 |
| Q5 | The arrow keys move a part, other keys reach the game | forever | yes | q5557 |
| Q6 | A kind's own height, on that kind's real plate only | forever | yes: x1.42 at 0.63 s on its way to 1.5 (a plate eases, 1.5 s a whole 100%); another kind's leaves it | q5557 |
| Q7 | Forever's plates take a Width | forever | yes, x1.297 for 130% | q5557 |
| Q8 | Which clients have the game's aggro bar color, what it reads | forever | there (nameplateThreatDisplay), reads "" (off) | q5557 |
| Q9 | What opening a view and changing a setting cost | forever | 11 ms (16 at most) and 17 ms, on clicks only | q5557 |
| Q10 | No scroll bar on any view | forever | 23 px on all (fixed: q2b46), 3 px left on the first view (fixed, pinned; the test reads the range now): none left | q5557, q2b46, q20d7 |
| Q11 | The big plate on Theme is as you have it after the pictures are worked out on it | forever | no: its name stayed in the bar with The game's picked (fixed in PlateLayout.lua, pinned: 300 walks of name setups each way, 55 of 600 wrong before): yes now | q2b46 shot 224024, q20d7 |
| Q12 | Easier to read (names 16, values 14, two headings, plate 140 high; since q7fab two columns in one bordered box, OK'd by the user in game): every view still fits, long languages too | both | yes offline (platepage.lua: views, long, de, fr, ru, zh, ko, es); yes in the game's letters on Forever, 37 views, 12 shots read | q7fab |
| Q13 | Parts shows every part that's on (debuffs, buffs, crowd control, marker), each gone with its switch; Elite mark and Can't interrupt as they're pointed at | both | yes: offline both (platepartspreview.lua), retail in game | q9c76 |
| Q14 | Retail's preview can be the game's plate (a copy of its template) | retail | yes, name in the bar as the real plates beside it; Combat Text's preview not seen (the page was off) | q9c76 |
| Q15 | The name's Width (and Alignment in styles that hang it by one point) shows on a real plate as on the preview | forever | no: a real plate's name refuses GetPoint, so SpanName gave up (the user 2026-12-28, 80% drawn at the whole bar). Fixed in PlateLayout.lua (where it hangs kept as it's set); offline on plates that refuse the read, 242 setup changes in each of two styles, old code fails; in game yes: 165.8 of 207.5 at 80%, 104.2 at 50%, left, center, right, in the bar and above it | platelayout.lua, q4d1c |

## Plan tree
Q7 no: Width leaves the page on Forever (a slider that does nothing). Q6 no: PlateTypeValue isn't reached on a live plate: the step logs the kind.
Q3 no: the failing view is named with how far. Q8 no setting: the Aggro line's "The game's" list hides the bar tick there.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-24 | q5557 platestyle | Q5-Q9; two bugs found in the shots (Q4, Q10) | Q3: the test's own backup made all 106 settings pages at once (6.1 s), and the kit's wait counted the freeze as its 6 s. Now only its page is made, and a wait looks 10 times at least |
| 2 | 2026-12-24 | q2b46 platestyle views themes | Q3, Q4 | two more bugs, in the shots only: 3 px of scroll on the first view (the check compared with the canvas, not the window), the big plate's name (Q11: no check read its place). Both are read by the test now |
| 3 | 2026-12-24 | q20d7 platestyle views themes | Q10, Q11 | nothing. In the shots the debuffs moved to X -2 with an Undo up: not a drag (it snaps under 3 to 0) nor a view (pinned offline), so most likely two presses of the left arrow with the mouse over the plate (the character was moving); the test put the setting back |
| 4 | 2026-12-25 | q7fab platestyle views | Q12 | retail in game. "General (The game's)" is left on Cast bar, more > Texture: Style General's own words |
| 5 | 2026-12-27 | qe120 platestyle parts (retail) | Q14 in part: the game's plate is built there, Parts opened in 14.5 ms | Q13: the test called GetEffectiveAlpha on the name, a text object without it; the lab's stand-in had it (now strict) |
| 6 | 2026-12-27 | q9c76 platestyle parts (retail) | Q13, Q14 | its one FAIL was the test's: the name sits in the bar in the game's style 0. Combat Text's own preview: its page was off, so no plate in its shot |
| 7 | 2026-12-28 | q4d1c platestyle width | Q15 | nothing: 7 pass, 0 errors, six shots right. A real name's GetWidth reads: the step's verdict takes it now. Not seen in game: the Classic nameplate style (offline only) |
