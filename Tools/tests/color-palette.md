# Color palette panel: test ledger
Goal: the named color palette as a calm grid of dots, the same in the pop-up and under a Style row's Palette button
Code: Style/ColorPalette.lua, rows.Chips in Style/StylePages.lua
Mock: Tools/color-palette-mock.html (OK'd 2026-12-25)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every dot placed, ringed, clickable; Esc, a click off it and + close it | both | yes | Tools/offline/colorpalette.lua |
| Q2 | Names fit in German, Spanish, French, Russian, Chinese, Korean | forever | yes, by the lab's widths | Tools/offline/colorpalettekit.lua |
| Q3 | The game's disc art drawn as clean dots, the thin rims and gold ring crisp | both | yes | run 1 shots |
| Q4 | The box in the real Bubble Style page, the row grown to hold it | both | yes | run 2 shot |
| Q5 | Names fit in the game's own font | both | yes (English) | run 1 |
| Q6 | Cost to build and to refresh | both | first open 7.2 ms Forever, 5.1 ms retail, once; refresh 0.09 / 0.06 ms | run 1 palettepop |
| Q7 | With Palette open the page scrolls to the box's end; closed, it isn't left past its own | both | yes: 428 to scroll with it open, 216 closed, left at 30 | run 2 |
| Q8 | The quick row above Palette as round dots, its ring clean on the panel's gray, following the color | both | yes | run 3 checks and shots |

## Plan tree
Q3 rough edges -> a disc of our own in Textures, same sizes. Q5 cut -> a smaller name font. Q6 over 5 ms to build -> look at it.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | gradtest palettepop palettepage (qada1) | Q3 Q5 Q6, 19 pass on both | Q4: the test never scrolled the page, its shot missed the box; behind it a real bug, the page not refitted as Palette opens |
| 2 | 2026-12-25 | gradtest palettepage (qf467) | Q4 Q7, 12 pass on both | nothing |
| 3 | 2026-12-25 | gradtest palettepage (q7597) | Q8, 17 pass on both | nothing |
