# Roll Vision's cards: a click as the whole window moves (fix card)
Fix: a click on Need could land on another item's card when the game's roll frames moved and our cards with them
Found by: release review of v2.1.78 (B254), 2026-12-28
Code: Visions/RollWindow.lua: Place, Moved (new); Visions/RollButtons.lua: Click
Clients: both
Base: a10b62b3

## Before / after
- Before: a card that changed places took no pick for 0.35 s; the whole window moving didn't count.
- After: it does, from 4 px on. A slow slide adds up.

## Who relies on the old behavior
- Players: only with rollTakeOver on. Dropping the cards after a drag also waits 0.35 s.
- Other features: none.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
How the window moved, when Need is pressed, which card.
Test: Tools/offline/rollmovedmatrix.lua forever
Test: Tools/offline/rollmovedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| roll-moved | moved=card press=at-once | window=90 picked | window=90 waits |
| roll-moved | moved=slowly press=at-once | window=24 picked | window=24 waits |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: off by default; at worst a press right after a move needs a second one. Its place is asked only as it's placed, not each frame.
