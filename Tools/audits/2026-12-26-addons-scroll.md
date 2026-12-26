# Addons page: a module opens at its top, back returns to where you were (fix card)
Fix: a suite's module opened scrolled down, and going back to the list lost your place
Found by: audit 2026-12-26
Code: UI/AddonsPage.lua: PlaceScroll (new, in ns.BuildAddonsPanel), AP.Open, AP.Home, AP.SetFilter
Clients: both
Base: 12169f33

## Before / after
- Before: a module opened from the bottom of its suite's page showed its bottom; back to the list was always the top.
- After: every page opens at its top; a back button returns to where that page was left.

## Who relies on the old behavior
- Players: nothing saved; the places are kept for the session.
- Other features: /cine conflicts sets a filter: that list starts at its top.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
The way taken between the list, a suite, a module and Find frames; the page's scroll range long, short, or still the
last page's until the next frame.
Test: Tools/offline/addonsscrollmatrix.lua forever
Test: Tools/offline/addonsscrollmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| addons-scroll | path=module | * | 0 |
| addons-scroll | path=modulesuite | * | * |
| addons-scroll | path=home | * | * |
| addons-scroll | path=homefrommodule | * | * |
| addons-scroll | path=findhome | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: scrolling on one page. The scroll frame is a stand-in: not seen in game.
