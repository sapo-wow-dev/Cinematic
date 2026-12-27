# Card Vision: Vitality restored moved to another spot (fix card, B221)
Fix: for who installed on v2.1.73 or v2.1.74, Vitality restored picked to another spot stayed 15% above it.
Found by: release review 2026-12-26
Code: Visions/CardsPage.lua: PutSpot
Clients: both
Base: b890eac7

## Before / after
- Before: those players' 15% (that version's start, kept for them by f8990f46) went with the card to its new spot. After: the card sits at the spot picked, as it did on v2.1.74.
- Not moved: the card stays 15% up, as they have it.

## Who relies on the old behavior
- A player who set exactly 15% themselves on this card and picks another spot: it goes too, as on v2.1.74 (the two can't be told apart). Any other height of theirs stays.

## States (the matrix)
Vitality restored and two other cards; Move up at the start's, 15% or a player's own; the same spot picked, or another.
Test: Tools/offline/cardspotputmatrix.lua forever
Test: Tools/offline/cardspotputmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-spot-put | card=revived up=shipped to=top | 0.15 | 0.00 |
| card-spot-put | card=revived up=shipped to=third | 0.15 | 0.00 |
| card-spot-put | card=revived up=shipped to=screen | 0.15 | 0.00 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one card, on a click on its place.
