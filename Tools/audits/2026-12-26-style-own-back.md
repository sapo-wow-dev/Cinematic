# Style: My own brings your look back, and nothing there changes in a fight (fix card)
Fix: a nameplate theme of your own, or a part switched Theme, Off, My own, came back as the theme's; and choices could be made mid-fight
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: Style/StylePage.lua: Changed, Unpack, Choose, Write
Clients: both
Base: 1368794a61818c06f0a73b9ec67a086bebb81fe0

## Before / after
- Before: your own look was lost in those two cases. In a fight only the themes were held off, a part's choice was not.
- After: your look comes back whichever way you go. In a fight every choice says it can't be changed, as a theme does.

## Who relies on the old behavior
- Players: the kept look is made by this page, new in this version.
- Other features: a shared code's kept word: still only that part's own settings, and plateTheme for Nameplates.
- Tests that encode it: stylepage, stylepagekit: unchanged.

## States (the matrix)
Which look is yours (a setting, a plate theme, both), the way there and back, in a fight or not.
Test: Tools/offline/styleownbackmatrix.lua forever
Test: Tools/offline/styleownbackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-own-back-forever | fight=yes | * | own mine |
| style-own-back-retail | fight=yes | * | own mine |
| style-own-back-forever | way=themeown | * | own mine |
| style-own-back-retail | way=themeown | * | own mine |
| style-own-back-forever | way=themeoffown | * | own mine |
| style-own-back-retail | way=themeoffown | * | own mine |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: this page's choices only.
