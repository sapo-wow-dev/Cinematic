# Style: Undo after The game's theme puts the Cooldown Manager page back on (fix card)
Fix: picking The game's theme can turn the Cooldown Manager page off (at the game's look), and Undo left it Off
Found by: checkup 2026-12-10 (952d39f4's review)
Code: Style/StyleThemes.lua: ns.StyleSnapshot (read by ns.ApplyStyleTheme for Undo, ns.UndoStyleTheme, StyleDemos.lua, Dev tests)
Clients: both
Base: f4f42fa6

## Before / after
- Before: The game's pick runs ns.SettleStyleToGame("theme"), which turns off every Interface page at the game's look, the Cooldown Manager's included. Its switch (cdmStyle) was in no theme's settings, so the snapshot Undo goes back to didn't hold it: after Undo the page stayed Off.
- After: the snapshot holds every Interface page's switch (ns.STYLE_GAME_OFF), so Undo puts each back as it was.

## Who relies on the old behavior
(`python -I Tools/audit.py refs StyleSnapshot RestoreStyleSnapshot styleThemeKept`, read.)
- Players: none rely on Undo leaving a page off.
- Other features: StyleDemos.lua keeps a snapshot before a demo and restores it after: now it puts the Cooldown Manager's and Combat Text's switches back too (a demo doesn't change them; as they were). Migrations.lua:4405 moves styleThemeKept as a whole.
- Other addons: none.
- Tests that encode it: Dev/PerfTest.lua's "Style off" window sets every snapshot key to its default: now the Cooldown Manager's and Combat Text's switches too (off, their defaults: the game's look it wants). Dev/MyThemesTest.lua, AuraPlateTest.lua, PreviewMatchUnits.lua restore a snapshot: more of what they changed comes back. styledemo.lua, unitmatch.lua, check.lua: old versions hold.

## States (the matrix)
Each Interface page on at its game's look, on The game's theme or one of ours; a theme picked (The game's, or one of ours); then Undo. Each cell: the switch after the pick and after Undo.
Test: Tools/offline/stylethemeundomatrix.lua forever
Test: Tools/offline/stylethemeundomatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-theme-undo | page=cdmStyle from=reel pick=game | pick=off undo=off | pick=off undo=on |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a player who picks The game's theme with the Cooldown Manager page on and unchanged, then Undo. Not proven offline: the Cooldown Manager's ring drawn again after Undo (it draws either way: the switch only says so).
Cost: on a theme pick, Undo and a demo only: ten table reads and writes more in the snapshot. No garbage beyond the snapshot table it already makes.
