# Nameplate Style: the cast bar's glows and My own border's size and color have their controls back (fix card)
Fix: since the one page (ac50a0ed) Important glow, Glow at you, and My own border's size and color had no control, and Reset page left what was saved (B161).
Found by: release review v2.1.74
Code: Plates/PlatePage.lua: BorderSize, BorderColor, the cast bar's and health bar's rows, castGlow, RowOwn, Follow, the page's RecordKey
Clients: both
Base: 993c4223

## Before / after
- Before: Border on My own drew its line at a size and color nobody could change, on the cast bar and on the health bar. The game's two cast highlights could only be changed in the game's Options.
- After: with My own picked, Border size and Border color sit under it, for All plates or one kind. Cast bar, more has a Glow row with the two highlights.
- Before: Reset page put back a cast color's red only. After: all of it.

## Who relies on the old behavior
- Players: saved values are read as before; only Reset page changes them.
- Other features: the settings and what draws them are untouched.
- Other addons: none.
- Tests that encode it: platepage.lua opens and uses every row; its checks are kept, and My own border's are new.

## States (the matrix)
Each setting: whether a row has it, and whether Reset page puts it back. The rows showing only with My own, for All plates and a kind, each click and its Undo, and the fit in every language: platepage.lua.
Test: Tools/offline/platecastrowsmatrix.lua forever
Test: Tools/offline/platecastrowsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-cast-rows | setting=importantglow | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=atyou | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=castsize | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=castred | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=castgreen | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=castblue | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=barsize | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=barred | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=bargreen | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=barblue | no row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=castinggreen | a row, kept by Reset page | a row, reset |
| plate-cast-rows | setting=castingblue | a row, kept by Reset page | a row, reset |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: rows on a settings page, made as the part is opened; nothing on a plate or a frame. Placed as Tools/plate-is-the-menu-plan.md says (a custom border's color on its own row while Custom; what makes a page longer than six rows goes one step in). Not seen in game.
