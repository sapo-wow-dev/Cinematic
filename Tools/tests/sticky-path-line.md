# Held preview over the path line, scroll ends at the settings card: test ledger
Goal: a Style page's held preview sits over the hub's path line (breadcrumb) and the page's scroll ends where the settings card ends, not past it by the room the preview left (the user, 2026-12-23).
Code: Style/StylePages.lua (PinSpot, HeldRoom, UpdateSticky's floor and `short`), Style/Studio/Studio.lua (keepRoom 1776)
Test: Dev/StyleStudioTest.lua, `/cine debug stylestudio` steps sticky, lookc

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the held card sit over the path line without covering the switch, search or menu buttons, with the rows starting at its bottom? | forever | YES: every page's sticky step passes (lifted 38, no path line control under it) | runs 1-3 (qd123, q8b5b, qfd4e) |
| Q2 | Does the scroll end at the settings card on Layout and Cast Bars with the preview held? | forever | NO: 134 and 125 px of blank at the end, floor shown, with the floor kept for `short` judged by the preview's height (run 2) and by the closing room (run 3) | runs 1-3 |
| Q3 | Why is the floor still shown after `short` was changed? | forever | BECAUSE THEY ARE SHORT: Layout range 277, room 179, spot 104 down: 98 left against 104 needed to hold (Cast Bars 237, 180, 134 from over). Run 5 keeps only the 8 + shortfall px | run 4 (qe6bc) |
| Q5 | Does a floor of only the shortfall end the scroll at the settings card, still held? | forever | YES: Layout ends 28 px over the view's bottom, Cast Bars 44 (they were 134 and 125), both held at the end; pages that don't hold end 33 over it, so the limit is now 50 | run 5 (qe41c) |
| Q4 | Do Default, Quick, Auras and Cast Bars fail "tab picked, reaching into the card" because of this change? | forever | NO: the same check failed in the 2026-12-11 logs; not in the pin code | runs 1-3 |

## Reevaluation before run 4
- Broke: run 3 expected `short` false for Layout and Cast Bars (range 277 minus the closing room about 110, offset small, so well over 8) and the floor to go; it stayed shown, so one of the inputs isn't what I assumed, or the floor is shown by something else.
- Unknown: the values `short` was judged on at hold time; whether the floor is made by another path.
- Covers: lookc's scrolled-to-the-end verdict now prints pin.shortWhy (short, range, room, scroll, over) for each held page.

## Reevaluation before run 5
- Broke: runs 2-3 assumed Layout and Cast Bars weren't short. They are: closing the room leaves less length than the scroll to their spot's top, so the hold would let go at their end.
- Unknown: does a floor of only the shortfall (about 14 px on Layout) end the scroll within 0-40 px of the settings card and keep them held at the end.
- Covers: lookc's scrolled-to-the-end verdict (gap 0-40, held true) on Layout and Cast Bars.
