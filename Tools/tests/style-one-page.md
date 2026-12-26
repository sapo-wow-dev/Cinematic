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

## Plan tree
Q3 no -> the piece's spot or its fit in SPOTS / MakePiece, from the logged sizes. Q4 no -> bigger cards, five at a time.
Q5 a hover over ~16 ms -> redraw only the pieces, not the settings' kept answers twice. All in run 1.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | stylepage (q5354, both) | Q3-Q6: 39 pass, 0 fail, 0 errors on each client; steps open, choices, shapes, links, off proven | Q7: the test never measured the card names, only the shots showed it. It does now |
| 2 | 2026-12-25 | stylepage themes (qa049, both) | Q7 on Forever: YES, 14 pass, 0 errors, shots looked at (Crimson Vanguard at 0.85, whole) | Q7 on retail: still queued |
