# Class themes: the Cast Bar switch works with a cast bar width of your own (fix card)
Fix: with a width of your own the line stayed on My own, however often it was clicked (B320)
Found by: release review (v2.1.82's, 2026-12-30)
Code: Style/Class/StyleBuilder.lua: FlipClass; Style/PlateCastStyle.lua: ns.CastPlayerSized, LookChanges
Clients: both
Base: 17ef1190

## Before / after
- Before: the click turned your bar's look off only, and the width kept it yours.
- After: the click turns your cast bar's page off: the class dresses the bar, the width stays saved, one Undo gives it back (the user's pick, 2026-12-31).

## Who relies on the old behavior
- Players: with a width of their own, the page's Quick rows (name place, timer) stop too, till the page is turned on again.
- Other features: LookChanges answers as before; without a width the click writes what it did.
- Other addons: none found.
- Tests that encode it: none: stylepage, castlook, castquick, ownlooksmatrix kept.

## States (the matrix)
Your bar's width (the game's, percent, pixels) and its look.
Test: Tools/offline/stylepage.lua forever
Test: Tools/offline/stylepage.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| class-cast-width | width=percent | yours, clicked yours, page on, look off | yours, clicked the class's, page off, look on |
| class-cast-width | width=pixels | yours, clicked yours, page on, look off | yours, clicked the class's, page off, look on |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one click's write. The stand-in has no real cast bar: its page's answer alone. Not seen in game.
Cost: one look at three settings a click; LookChanges does the work it did.
