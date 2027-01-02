# Range Vision: Distance's Show is for every old Distance row (fix card)
Fix: with several Distance rows in a place from before its group, Show, Show in and the least time changed only the first; the rest kept showing, with no control to reach them
Found by: audit 2027-01-02 (never released: ab07b267)
Code: Visions/RangePage.lua: DistanceRows, Here, Go; Visions/RangeDistance.lua: SetWhen
Clients: both
Base: ab07b267

## Before / after
- Before: Show: Out of range, and the distance still showed in range, by the second row.
- After: what you pick goes to every Distance row of that place. Until you pick something, rows that differ stay as they are.

## Who relies on the old behavior
- Players: none, the group isn't released. Opening the page writes nothing.
- Other features: + still takes the other rows in one by one (o.others); the first row stays the one with the spell and ranges.
- Other addons: none.
- Tests that encode it: rangedistancepage, rangepage: kept.

## States (the matrix)
The place, one to three Distance rows, alike or not, an icon beside them, what's picked, the page on or off.
Test: Tools/offline/rangedistanceshowmatrix.lua forever
Test: Tools/offline/rangedistanceshowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-distance-show | rows=2 page=on pick=always | * | always always |
| range-distance-show | rows=2 page=on pick=out | * | out out |
| range-distance-show | rows=2 page=on pick=in | * | in in |
| range-distance-show | rows=3 page=on pick=always | * | always always always |
| range-distance-show | rows=3 page=on pick=out | * | out out out |
| range-distance-show | rows=3 page=on pick=in | * | in in in |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with two or more Distance rows in one place. Show in goes to all rows by the page's own copy, checked offline only by which rows are picked.
