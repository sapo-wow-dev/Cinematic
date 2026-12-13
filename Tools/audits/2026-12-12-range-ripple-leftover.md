# Range Vision: a ripple with no enemy (fix card)
Fix: a ring could ripple out from under you after the enemy had died, been cleared or been swapped for another
Found by: audit 2026-12-12 (checkup e6893d10.., Range Vision before its first release)
Code: Visions/RangeLooks.lua: Draw, ClearLooks, Wake, ns.RangeLooksNewTarget
Clients: both
Base: b09bb26c

## Before / after
- Before: coming into range while a ring was in its second half kept one more waiting. It played even with that enemy gone, another picked, or Range Vision turned off and on again.
- After: the waiting ring goes with its enemy.

## Who relies on the old behavior
- Players: none yet (Range Vision hasn't been in a release).
- Other features: none.
- Tests that encode it: rangelookssnap.lua (unchanged).

## States (the matrix)
Into range in a ring's first or second half, then nothing, the enemy dead, the target cleared, another one, Range Vision off and on.
Test: Tools/offline/rangeripplematrix.lua forever
Test: Tools/offline/rangeripplematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-ripple | half=second then=dies | a ring starts | none |
| range-ripple | half=second then=cleared | a ring starts | none |
| range-ripple | half=second then=another | a ring starts | none |
| range-ripple | half=second then=off | a ring starts | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one look.
Cost: one test a frame while the looks are drawn with no enemy. No garbage.
