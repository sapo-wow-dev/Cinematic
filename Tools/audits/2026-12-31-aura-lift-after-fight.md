# A target's buff row goes back after the fight (fix card)
Fix: a class's art gone from the target in a fight left its buff row raised after it
Found by: release review (v2.1.82's, 2026-12-30)
Code: Style/UnitAuraLift.lua: Lift, Apply, Watch
Clients: both
Base: c30b1389

## Before / after
- Before: the row stayed at the art's edge till the game placed it again.
- After: back at the first aura change after the fight.

## Who relies on the old behavior
- Players: none.
- Other features: the early way out of 2026-12-03-inert-unit-styles stays with nothing owed, and in fights.
- Other addons: none found.
- Tests that encode it: none: auralift's others kept.

## States (the matrix)
Art gone or another's, in a fight or not, the row protected or not.
Test: Tools/offline/auralift.lua forever
Test: Tools/offline/auralift.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| aura-lift-after-fight | to=none fight=yes protected=yes | one class's edge, then one class's edge | one class's edge, then the game's place |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: no protected frame is moved in a fight. That Forever's row is protected isn't proven; if it isn't, this never showed.
Cost: one table read an aura change.
