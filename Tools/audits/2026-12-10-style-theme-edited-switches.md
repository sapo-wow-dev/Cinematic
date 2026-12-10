# Style: a theme of ours isn't "with your changes" for the Minimap or Nameplates page off (fix card)
Fix: a player on a theme of ours with the Minimap or Nameplates page off saw the theme as edited ("with your changes", "(changed)") with nothing of theirs changed
Found by: checkup 2026-12-10 (952d39f4's review)
Code: Style/StyleThemes.lua: Judged (new), ns.StyleThemeEdited, EditsOver (its callers: Remade, ns.AddMyStyleTheme with your changes, ns.SaveMyStyleTheme)
Clients: both
Base: 192df92d

## Before / after
- Before: since 952d39f4 our themes' settings hold minimapStyle = true and handlePlateStyle = true. With either page off (turned off by you, or at the game's look by a profile load's settle), the theme read "with your changes" and the General page offered to save them; a theme of yours made "with your changes" kept the page Off in it.
- After: those two switches aren't compared, as before 952d39f4 when no theme held them. A pick still turns both on. Every other switch (Unit Frames and the rest) is judged as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs StyleThemeEdited EditsOver`, read.)
- Players: none from before 952d39f4 (unreleased): the two switches were never judged then.
- Other features: the General page's name line and picker tags, Welcome.lua:1669 (the themes shelf shows while the theme isn't edited: now also with those pages off), Remade (a theme of yours remade keeps your edits: no longer the two switches, the pick turns them on), ns.AddMyStyleTheme / ns.SaveMyStyleTheme (the two switches no longer saved into a theme of yours).
- Other addons: none.
- Tests that encode it: Dev/MyThemesTest.lua (edits by the bar texture: unchanged), check.lua and styledemo.lua (old versions hold, below).

## States (the matrix)
The theme (one of ours, The game's), the page (Minimap, Nameplates, and Unit Frames as the control), its switch on or off. Each cell: edited or not, and the switch a theme of yours made with your changes holds.
Test: Tools/offline/stylethemeeditedmatrix.lua forever
Test: Tools/offline/stylethemeeditedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-theme-edited | theme=reel page=minimapStyle switch=off | edited=yes saved=false | edited=no saved=- |
| style-theme-edited | theme=reel page=handlePlateStyle switch=off | edited=yes saved=false | edited=no saved=- |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: players on a theme of ours with the Minimap or Nameplates page off; they no longer see "with your changes" for it, and a theme of theirs saved with changes no longer holds those pages Off (picking it turns them on, as a theme of ours does). Not proven offline: the General page's name line and tags drawn.
Cost: StyleThemeEdited runs on the General page's draws and the picker (not per frame): one table lookup more per theme setting. No garbage.
