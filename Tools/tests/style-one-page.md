# Style, one page: test ledger
Goal: one Style page, its line after Visions: a theme, then Theme / My own / Off for each part.
Code: Style/StylePage.lua, Style/StyleThemes.lua (THEME_PARTS, StyleThemeWrites, WithStyleTheme), Style/GeneralStyle.lua,
Migrations.lua (stylePartsV1), Options.lua (menu.inPage, MOVED_PAGES), UI/OverviewPage.lua. Plan: Tools/style-one-page-plan.md.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Each choice saved, a theme leaves My own and Off, Undo puts all back? | both | YES offline | Tools/offline/stylepage.lua, stylepagekit.lua |
| Q2 | Players' old Frames / Panels / Visions ticks kept, part by part? | both | YES offline | stylepage.lua ("before: ...") |
| Q3 | Every live sample drawn inside the stage, at the right size, in the real game? | both | YES, both clients | run 1 open, shots |
| Q4 | Theme cards readable at 80 x 32, portraits drawn? | both | Portraits yes. Names: Crimson Vanguard was cut (both), and on retail The game's came back small after paging (SetFont stays, all.fontstring.same-font-object-after-setfont). Fixed by text scale: see Q7 | run 1 shots |
| Q5 | What a hover and a pick cost in game? (offline: 6-11 ms, 32-39 ms) | both | Hover 45-69 ms Forever, 24-31 ms retail (The game's 20 / 8); pick 65-93 / 41-51 ms. Once per hover or click, nothing per frame | run 1 themes |
| Q6 | The old pages' way back clear of everything? | both | YES | run 1 links, shots |
| Q7 | Every theme name whole on its card, and back to full size after paging? | both | open | run 2 themes |
| Q8 | Simpler page (2026-12-26, "too much"): first view, Customize, Fonts: samples in place at both stage heights, all in the window? | both | YES, both clients | run 3 |
| Q9 | A row's word: its rounded list opens over the rows, inside the page, and shuts? | both | YES, both clients | runs 3, 4 |
| Q10 | Search and Unload Style in "..." on Style only, no icon left behind? | both | YES, both clients | run 3 |
| Q11 | Choices in the picture (2026-12-26, "mostly just previewer"): name and choice whole under each sample, clear of it? | both | YES offline (en, de, fr, ru, ko, zh); YES in game (q4866) | stylepage.lua, stylepagekit.lua; run 5 |
| Q12 | More, Customize and Fonts in one: all in the window, with a border of your own's Size and Color too; their lists inside the page? | both | YES offline; YES in game (q4866) | run 5 |
| Q13 | Interface off: its switch on the first view, and pressed there it's back on? | both | YES offline; YES in game (q4866) | run 5 |

## Plan tree
Q3 no -> the piece's spot or its fit in SPOTS / MakePiece, from the logged sizes. Q4 no -> bigger cards, five at a time.
Q5 a hover over ~16 ms -> redraw only the pieces, not the settings' kept answers twice. All in run 1.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | stylepage (q5354, both) | Q3-Q6: 39 pass, 0 fail, 0 errors on each client; steps open, choices, shapes, links, off proven | Q7: the test never measured the card names, only the shots showed it. It does now |
| 2 | 2026-12-25 | stylepage themes (qa049, both) | Q7 on Forever: YES, 14 pass, 0 errors, shots looked at (Crimson Vanguard at 0.85, whole) | Q7 on retail: not run, taken off the queue 2026-12-26 (the page is being rebuilt simpler; test names on retail with that one) |
| 3 | 2026-12-26 | stylepage (q0d9c, both) | Q7-Q10. Forever 55 pass; retail 54 pass, 1 fail: the open list was shut by a click or the dungeon's loading screen before the press that should shut it (open in its shot); the test opens it again now | hover 36-48 ms Forever, 56-83 ms retail; a pick 51-62 / 93-122 ms, once each |
| 4 | 2026-12-26 | stylepage open shapes (q1bcd, both) | Q9: 23 pass each, no error of ours; lists inside the page, arrows level (every shot opened, at 1920x1200). The shots showed "General (false)" in the font lists (Recipes.lua, old bug): fixed after it, proven offline | - |
| 5 | 2026-12-26 | stylepage (q4866, both) | Q11-Q13 YES. Forever 60 pass, 2 fail; retail 61 pass, 1 fail; no error; every shot opened. All 3 fails are the test's: (a) it wanted the choice beside its name, the game's wider font puts it under it in English too (whole, clear); (b) Forever's border was custom already, so its change made no step and its 2nd Undo took back an older one. Reproduced (stylepagekit.lua forever custom), fixed, 62 pass offline in all 4 | hover 19-39 ms Forever, 8-29 retail; a pick 48-52 / 42-50 ms |
