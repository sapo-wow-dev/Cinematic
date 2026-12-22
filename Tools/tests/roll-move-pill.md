# Roll Vision's move pill (Visions/RollWindow.lua MoveBar), option A from Tools/roll-move-bar-mock.html

## Runs
| Run | Date | Command | Answered | Still open, and why |
|-----|------|---------|----------|---------------------|
| 1 (q00d8) | 2026-12-21 | rolllook move editmode | pill drawn, sides saved; drag verdict FAIL: the user missed the drag | Edit Mode: active segment has no gold fill |
| 2 (q10e6) | 2026-12-21 | rolllook move editmode | 8 pass: drag kept (264,953 to 785,763) | Edit Mode shot again shows lines, no fill |
| 3 (qd68e) | 2026-12-21 | rolllook editmode (probe) | state identical in Move and Edit Mode (fill 1-9 on, gold, alpha 1); shot fine | not reproduced: the probe opened the pill in Move first |

## Reevaluation before run 4
- Broke: run 3's probe opened and closed the pill in plain Move before Edit Mode, so it did not repeat runs 1 and 2 (Move step first, Done pressed, then Edit Mode); the bad shot did not come.
- Unknown: whether the fill piece colors are right in the bad render (log in runs 1-2 had no probe), or Edit Mode's layer hides the fill; whether it needs the pill to have been shown and closed by Done first.
- Covers: run 4 = `move editmode` as run 2, with the probe now AFTER the Edit Mode shot's state is read (Edit Mode first, plain Move after) and a shot of each: the bad render, if it comes, has its fill pieces logged beside it.
