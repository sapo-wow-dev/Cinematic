# Range Vision: Distance's Range list has a plain distance once (fix card)
Fix: a plain distance as the farthest range was in the Range list twice, once under Spells as "-20, 20 yd"
Found by: audit 2027-01-02
Code: Visions/RangeHint.lua: RangeHintChoices; Visions/RangePage.lua: DrawScene
Clients: both
Base: ab07b267

## Before / after
- Before: pick 20 yd for the farthest range, and the list had "-20, 20 yd" under Spells and "20 yd" under Distances, both as picked. The Icon tile on Looks asked for a picture of spell -20.
- After: it is there once, under Distances. The Icon tile shows your main attack.

## Who relies on the old behavior
- Players: none, the group isn't released (ab07b267).
- Other features: a spell picked and off your bars now stays in the list, as before.
- Other addons: none.
- Tests that encode it: rangehint, rangepage, rangedistancepage: kept.

## States (the matrix)
The place, what the row is on (a distance, a spell on your bars or off them, melee, both Autos), bars full or empty, a closer range or not, which one is picked.
Test: Tools/offline/rangedistancelistmatrix.lua forever
Test: Tools/offline/rangedistancelistmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-distance-list | on=-20 | * | 1 in the list |
| range-distance-list | on=-40 | * | 1 in the list |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the words on the closed dropdown in game weren't looked at; they come from the same list.
