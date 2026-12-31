# Range Vision: the distance lined up by its left or right end (fix card)
Fix: the distance is centered, so its ends move as the words change; new: Position > Align text, Left, Center or Right
Found by: player case (Papyrus, Discord, 2026-12-30)
Code: Visions/RangeMarks.lua: RangeWordsAt; RangeStage.lua, RangePage.lua: the picture and the line
Clients: both
Base: c30b1389

## Before / after
- Before: centered on Above, Below, On it and a dragged spot.
- After: Center as before, the default. Left or Right: that end stays put, at the end of the room the longest words take.

## Who relies on the old behavior
- Players: the default is center: nothing moves.
- Other features: the page's picture uses the same function.
- Other addons: none.
- Tests that encode it: rangepage, rangemotion: kept.

## States (the matrix)
The place, the side, alone or with an icon, the choice, the size; the other place's distance is in each outcome.
Test: Tools/offline/rangealignmatrix.lua forever
Test: Tools/offline/rangealignmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-align | side=above align=left | * | * |
| range-align | side=above align=right | * | * |
| range-align | side=below align=left | * | * |
| range-align | side=below align=right | * | * |
| range-align | side=on align=left | * | * |
| range-align | side=on align=right | * | * |
| range-align | side=free align=left | * | * |
| range-align | side=free align=right | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
none for existing players: a new choice, off by default.
Cost: none each frame; one setting read as the words are drawn.
