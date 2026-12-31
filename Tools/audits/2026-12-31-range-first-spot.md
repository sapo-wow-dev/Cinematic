# Range Vision: the first icon stands in its place from login (fix card)
Fix: with two or more spell icons under you, on a row kept from before v2.1.81, the first lay on the next one (B331)
Found by: player case (Papyrus, Discord, 2026-12-30)
Code: Visions/RangeHint.lua: the mark's first anchor
Clients: both
Base: c30b1389

## Before / after
- Before: since v2.1.82, after each login: the first icon 20 px (two icons) or 40 px (three) too far right, on the next one, till a move or Reset.
- After: on its spot from the start, one gap from the next.

## Who relies on the old behavior
- Players: none could want it. A row set up since v2.1.81, or moved since, has no nudge: same place as before.
- Other features: the looks and the other icons already hang on the same spot.
- Other addons: none.
- Tests that encode it: rangerowspotmatrix (one login for all its cells, so it missed this), kept.

## States (the matrix)
Two or three icons, a row kept or new, how the first comes in (Rise moved it, which hid the bug). The game loaded again for each cell.
Test: Tools/offline/rangefirstspotmatrix.lua forever
Test: Tools/offline/rangefirstspotmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-first-spot | row=kept enter=fade | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only the kept rows it was wrong for. In game: the login itself (offline: the files loaded again).
Cost: none, one anchor at load.
