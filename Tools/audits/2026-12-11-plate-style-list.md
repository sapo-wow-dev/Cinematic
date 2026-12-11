# Nameplate style: the list follows the game's own menu (fix card)
Fix: the Style hub's Nameplate style offered six styles on every client; WoW Forever's own menu has four, so two picks did nothing the game's menu knows
Found by: audit 2026-12-10 (the nameplate respect-holds plan)
Code: Style/PlateHealthStyle.lua: ns.GamePlateStyleChoices; Style/Studio/Frames/GeneralBand.lua and Style/GeneralStyle.lua: the stylePlate row; GameSettingsPage.lua: the style's name and menu
Clients: both
Base: 67bb0076

## Before / after
- Before: Nameplate style listed Modern, Thin Bars, Blocky Bars, Clean Health, Blocky Cast, Legacy Red on WoW Forever too, whose own menu has only Thin, Modern, Block and Cast Focus.
- After: the list is the game's own menu on that client, in its order and its words. A pick saved from the old list that the menu doesn't have stays at the end, named as before, so it isn't lost. No menu to read: our six, as before.

## Who relies on the old behavior
- Players: a saved pick of Clean Health or Legacy Red on Forever: kept, shown at the end.
- Other features: Held Game Settings page names the style from the same list now (GameSettingsPage.lua).
- Other addons: none.
- Tests that encode it: Dev/GameSettingsEditTest.lua (reads ns.GamePlateStyles only: unchanged).

## States (the matrix)
The game's menu as Forever's, as retail's or none to read; the style saved: The game's, one the menu has, one it doesn't.
Test: Tools/offline/platestylelistmatrix.lua forever
Test: Tools/offline/platestylelistmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-style-list | menu=forever saved=game | 0,1,2,3,4,5 | 1,0,2,4 |
| plate-style-list | menu=forever saved=offered | 0,1,2,3,4,5 | 1,0,2,4 |
| plate-style-list | menu=forever saved=notoffered | 0,1,2,3,4,5 | 1,0,2,4,5 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the menu's words change on Forever. Not proven offline: that NameplatesOverrides is loaded when our menu opens (it's in Blizzard_SettingsDefinitions_Frame; not loaded, our six show as before); the in-game run reads the list.
