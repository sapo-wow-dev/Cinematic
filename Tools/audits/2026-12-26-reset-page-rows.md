# Reset page resets the Show in rows of the Interface pages, Mouseover, Cursor and Controls again (fix card)
Fix: Reset page left every Show in answer of the new pages as it was
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: UI/ShowKit.lua: RecordIn; Options.lua: RecordedAs in RecordKey and RecordRow
Clients: both
Base: 051a833dcdd3fba80dad3b22849aae6f6019996a

## Before / after
- Before: Reset page put the page's sliders and ticks back, but its frames kept their Show in answers and rules.
- After: those go back too, only that page's own rows; every other page's stay.

## Who relies on the old behavior
- Players: none: a Reset that did half.
- Other features: the profiles' and copy lists read the same records: they now find these rows as well.
- Tests that encode it: showlistresetmatrix (its pins were right, 17 pages failed), checkupfixeskit.

## States (the matrix)
Every page, its own row or another page's (Tools/offline/showlistresetmatrix.lua).
Test: Tools/offline/showlistresetmatrix.lua forever
Test: Tools/offline/showlistresetmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| show-list-reset-forever | row=own | * | reset |
| show-list-reset-retail | row=own | * | reset |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a click on Reset page; another page's rows staying is pinned for every page.
