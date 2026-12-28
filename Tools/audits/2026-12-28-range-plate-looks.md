# Range Vision: the beacon and arrows clear the nameplate's own icons (fix card)
Fix: the beacon lay on your debuffs, the arrows on crowd control, the marker, the elite mark and buffs, and the Layout tab left the beacon at its old height
Found by: audit 2026-12-28 (Range Vision, bugs like B267-B269)
Code: Visions/RangeMarks.lua: PlateRow, RangePlateOver, RangePlateEnd, RowChanged, RangePlateMoved; Visions/RangeLooks.lua: Rows, Hang, DrawArrows, DrawBeacon
Clients: both
Base: 1a0632fe

## Before / after
- Before: the beacon and arrows were placed from the bar and name only; a change on the Layout tab moved them only at the next target.
- After: they go past what is there and back as it goes; a Layout change moves them at once.

## Who relies on the old behavior
- Players: with none of those icons up, both stay where they were.
- Other features: the icons and distance on the plate use the same rows (rangeplaterows passes as it was).
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Marks on the plate or not, which row holds icons, landing before or after the look is up, or gone again; the name moved into the bar while up.
Test: Tools/offline/rangeplatelooksmatrix.lua forever
Test: Tools/offline/rangeplatelooksmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-beacon-debuffs | row=debuff | 4 over the name, ON THE DEBUFFS | 29 over the name, clear |
| range-beacon-debuffs | row=tworows | 4 over the name, ON THE DEBUFFS | 54 over the name, clear |
| range-arrows-rows | client=forever | left past the bar, right past the bar | * |
| range-arrows-rows | client=retail | left past the bar, right past the bar | * |
| range-looks-layout | how=while-up | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: the arrows now hang on the game's icon rows (the bar if the game refuses). The rows' real places seen in game (q508f, Forever); the Layout tab's change through its own code in Tools/offline/rangelayoutreal.lua, not in game.
Cost: up to three rows read as a plate is hung and as one of its rows changes size; nothing each frame but two reads while the arrows move.
