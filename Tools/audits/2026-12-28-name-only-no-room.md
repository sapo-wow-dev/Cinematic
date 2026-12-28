# Nameplates: a name alone takes no room (fix card)
Fix: a unit shown by its name alone kept its unseen bar's whole room in the game's stacking, so names stood far over their units and lifted others
Found by: the user, 2026-12-28 (an enemy player's minions' names far over them); the rest of B198's fix (2026-12-26-plate-stack-box.md)
Code: Plates/PlateClicks.lua: Decide, Shows
Clients: forever (retail: untouched, the call not proven there)
Base: fec517e3

## Before / after
- Before: a plate up for its name alone was measured whole, its invisible bar and all.
- After: no bar to see, no room: the name stays right over its unit. Names may overlap each other or a bar near them (the user's choice, 2026-12-28). A plate with its bar up: as before.

## Who relies on the old behavior
- Players: no setting. Names of units close together were spaced apart, now they can overlap.
- Other features: Quest Sense's light on a name alone: still takes no more room than the name does, now none.
- Other addons: with one that draws the plates or sets its own box, ours is never set, as before.
- Tests that encode it: platestackmatrix (changed below); plateclicks, clicksfightmatrix, clickswalkmatrix (clicks as before).

## States (the matrix)
what shows (bar, name, mark, nothing), Quest Sense's light, asleep, when (calm, a fight's start, in one, the plate's next unit), a nameplate addon, client.
Test: Tools/offline/platestackmatrix.lua forever
Test: Tools/offline/platestackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-stack | client=forever shows=name light=no asleep=no addon=none | own | none |
| plate-stack | client=forever shows=name light=no asleep=yes when=start addon=none | own | none |
| plate-stack | client=forever shows=name light=no asleep=yes when=fight addon=none | own | none |
| plate-stack | client=forever shows=name light=yes addon=none | plate | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/platestackmatrix.lua | shows=name | own (plate with the light) | none | the user, 2026-12-28: "Build it, no room" |

## Risk
medium: every enemy shown by its name alone on Forever. Proven in game out of a fight (q4362): beside a whole plate a name came down 36 px, twice; it can then sit behind that plate's bar. In a fight the calls are taken, but where plates then sit is not measured (Tools/tests/plate-stacking.md, Q15). Cost: nothing per frame; one call as a plate goes between name and bar, one small frame a plate.
