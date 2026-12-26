# Unit Frames and Party & Raid: the page's icon goes by any of its parts, before it was opened too (fix card)
Fix: with the page's first part off and another on, its icon said off, and a right-click turned all of it on
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: Options.lua: TileSwitch, ns.PageSwitchNow; UI/ShowPages.lua: Kit.Page's KeyNow
Clients: both
Base: 084299591bee198b5d7f338f732f00b6aea99db1

## Before / after
- Before: the icon's dot, the Overview and a right-click went by the first part till the page was opened.
- After: on while any part is; a right-click turns them all off, and the next brings back just those that were on.

## Who relies on the old behavior
- Players: none.
- Other features: the Overview, the off card, folder tabs' greying read the same switch.
- Tests that encode it: showpagesmatrix, overview tests: unchanged.

## States (the matrix)
The page opened before or not, which parts are on.
Test: Tools/offline/sectionswitchmatrix.lua forever
Test: Tools/offline/sectionswitchmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| section-switch-forever | on=second | * | * |
| section-switch-retail | on=second | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: two pages, with only a later part on. Read as the menu is drawn: at most three yes/no more a page.
