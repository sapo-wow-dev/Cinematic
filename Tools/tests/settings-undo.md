# Settings pages > Undo: test ledger
Goal: each edit on a settings page taken back one by one from the arrow by the dots, Ctrl+Z, or Redo in the dots' menu; gone with a /reload.
Code: UI/Undo.lua, Options.lua (menu.AddUndo, MakePageBar), Style/Studio/Editor.lua, Profiles/Profiles.lua ("edit"), GameSettingsPage.lua.

## Known offline
- undo.lua rules, both clients: the arrow, one drag one step, pages apart, Redo, Reset page, typed values, colors, keys, game settings, a profile switch, closing.
- undo.lua walk, both clients: about 1200 edits made by clicking every page's controls, each undone and redone whole (Graphics+ found missing there, fixed).
  No edit made there: Game settings (rules has its own check), CineMode, Effects, Visions General, Interface Recolor (off in the walk) and the pages with nothing to set.
- undo.lua cost: the copy as the settings open about 10 ms and 660 KB while open, a click's compare about 3 ms, an undo about 10 ms.
- Menu Lab, both clients: no new finding.

## Questions for the game (Forever)
| # | Question | Answer | From |
|---|----------|--------|------|
| Q1 | The arrow: hidden, shown, clear of what's beside it, looks right? | yes, on five pages; the tip and the gold row too | run 1 |
| Q2 | Redo, and pages apart, in the real menu? | yes | run 1 |
| Q3 | What the copy, a compare and an undo cost for real? | copy 6.0 ms, a compare 2.9 ms (most 3.3), an undo 7.7 ms | run 1 |
| Q4 | A real click is one step, Ctrl+Z puts it all back and it glows? | yes: a slider dragged, one step, all back, the row gold | run 1 |

## Plan tree
Q1 covers something: move the arrow in menu.AddUndo. Q3 slow: compare only the page's own settings. Q4 two steps, or none: log the mouse events around the press.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qe9ef) | 2026-12-29 | undo, all | Q1 to Q4, 33 pass, 0 errors | None. Height's step was named "Top bar" (search's name): fixed, checked offline. Retail not run in game. |
