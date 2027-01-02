# Range Vision: the distance shows with no attack on your bars (fix card)
Fix: with no attack on your bars a Distance never showed, even with plain distances picked in it
Found by: audit 2027-01-02
Code: Visions/RangeHint.lua: Evaluate; Visions/RangeDistance.lua: D.Farthest
Clients: both
Base: 698cfe27

## Before / after
- Before: no attack on your bars, 5 and 20 yd added to Distance: nothing on the nameplate or under you.
- After: it shows, in its ranges' colors; the farthest distance you gave it counts as its range (past it: the out of range color).

## Who relies on the old behavior
- Players: none, the group isn't released (ab07b267).
- Other features: an icon, a look, a sound or a click with no attack: still nothing. A distance with no range added: still nothing. The watch's pace runs for it, as for any set range.
- Other addons: none.
- Tests that encode it: rangedistance, rangevisionevents, rangekeepmatrix: kept.

## States (the matrix)
The place, bars full or empty, a distance or an icon, ranges added or not, its Show, how far the target is, an enemy or a friend.
Test: Tools/offline/rangedistancebarematrix.lua forever
Test: Tools/offline/rangedistancebarematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-distance-bare | bars=empty look=distance ranges=5 and 20 target=enemy | nothing | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with no attack on your bars. In game it's seen only with a stand-in for the distances.
