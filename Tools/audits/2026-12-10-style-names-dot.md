# Style General: one Names card, its dot as its switch (fix card)
Fix: since d6797251 (Names a Style page again) Style General drew two Names cards side by side in Nameplates: the hub's own, with its switch's dot, and the old extra (a card for a page that was no icon of the hub), with no dot
Found by: checkup 2026-12-10 (check hubcards: "Style General: Name Style's dot as its switch (false)", red since d6797251)
Code: Options.lua: ns.HubCards (opts.extra); Style/GeneralStyle.lua's extras list
Clients: both
Base: a07ecee8

## Before / after
- Before: Style > General, Nameplates: Names twice, the second with no on/off dot.
- After: Names once, with its dot (On, or Off while it or Enable Style is off) and its Theme tick, as before d6797251 made it a page.

## Who relies on the old behavior
(`python -I Tools/audit.py refs HubCards "Name Style" hubCardsMade`.)
- Players: none saved.
- Other features: Style General's Theme ticks and turn-back arrows go by the card's page (byPage[card.entry.open]): the hub's Names card gets them.
- Other addons: none.
- Tests that encode it: Tools/offline/hubcards.lua's "a card a page" added Name Style to the list it wants by hand (an extra), so it counted the two cards as right.

## States (the matrix)
The card (Names, or Cast Bars as the control: an extra whose page is no card of the hub) x Name Style's switch x Enable Style.
Test: Tools/offline/stylenamesdotmatrix.lua forever
Test: Tools/offline/stylenamesdotmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-names-dot | card=Names switch=on style=on | 2 card(s): On, no dot | 1 card(s): On |
| style-names-dot | card=Names switch=on style=off | 2 card(s): Off, no dot | 1 card(s): Off |
| style-names-dot | card=Names switch=off style=on | 2 card(s): Off, no dot | 1 card(s): Off |
| style-names-dot | card=Names switch=off style=off | 2 card(s): Off, no dot | 1 card(s): Off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/hubcards.lua | Style General: a card a page | Name Style added to the wanted list by hand (as an extra) | added only when it's no card of the hub already | "Yes, OK it" (the user, 2026-12-10) |

## Risk
low: an extra is skipped only when its page is a card already; Cast Bars and Quest Item Button stay (pinned, hubcards passes both clients). Cost: one table look per extra, at build.
