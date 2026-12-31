# A target's buff row goes back as the fight ends (fix card)
Fix: the row stayed a few points off after a fight till the target's next aura or target change
Found by: release review (v2.1.83's, 2026-12-31)
Code: Style/UnitAuraLift.lua: Lift
Clients: both
Base: 1d4309b4

## Before / after
- Before: a class's art changed on the target in a fight: its buff row was put right only at the first aura change after it.
- After: put right as the fight ends.

## Who relies on the old behavior
- Players: none.
- Other features: 2026-12-31-aura-lift-after-fight's way (the next aura change) stays, for a fight's end that comes with the frame still locked.
- Other addons: none found.
- Tests that encode it: none: auralift's others and inertunitstylematrix kept.

## States (the matrix)
Art gone or another's, in a fight or not, the row protected or not, then only the fight's end.
Test: Tools/offline/auralift.lua forever
Test: Tools/offline/auralift.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| aura-lift-fight-end | to=none fight=yes protected=yes | one class's edge, then one class's edge | one class's edge, then the game's place |
| aura-lift-fight-end | to=other-class fight=yes protected=yes | one class's edge, then one class's edge | one class's edge, then the other's edge |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: nothing protected is moved in a fight. That the row is protected on Forever isn't proven; if it isn't, this never showed. Not seen in game.
Cost: nothing with no row owed: the event is listened to only while one is.
