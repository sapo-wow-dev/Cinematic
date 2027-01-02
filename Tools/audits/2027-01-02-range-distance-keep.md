# Range Vision: a range is kept while its attack is off your bars (fix card)
Fix: with five ranges in Distance, one whose attack was off your bars as you added another was dropped for good at the next change
Found by: audit 2027-01-02
Code: Visions/RangeDistance.lua: D.Read
Clients: both
Base: ab07b267

## Before / after
- Before: Melee with a color, no melee attack on your bars, + pressed up to five: with the attack back, Melee didn't come back, and the next change deleted it.
- After: it's kept in the settings, out of sight while there are five, and back as soon as you remove one.

## Who relies on the old behavior
- Players: none, the group isn't released (ab07b267).
- Other features: the game's colors read the same list: five at most, as before.
- Other addons: none.
- Tests that encode it: rangedistance, rangedistancepage: kept.

## States (the matrix)
The place, how many others, melee saved first or last, its attack away never, at a change or at a +, then no change, one or two.
Test: Tools/offline/rangedistancekeepmatrix.lua forever
Test: Tools/offline/rangedistancekeepmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-distance-keep | others=3 away=at a plus after=edit | * | 5 saved, melee kept, 5 shown |
| range-distance-keep | others=3 away=at a plus after=edit twice | * | 5 saved, melee kept, 5 shown |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a sixth range can be saved and not shown. The list is read only when a setting or your bars change, so no cost in play.
