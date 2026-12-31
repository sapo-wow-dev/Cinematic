# A boss fight always has a card (fix card)
Fix: neither the Boss card nor Entering combat's showed when the combat flag came before combat's event
Found by: release review (v2.1.82's, 2026-12-30)
Code: Visions/CombatVision.lua: PullCard, the combat watcher
Clients: both
Base: c30b1389

## Before / after
- Before: with the Boss card in a letterbox bar, With no letterbox on Don't show and no letterbox up: no card at all.
- After: Entering combat's card plays, as at any other pull.

## Who relies on the old behavior
- Players: who set both rows on the Boss card. Pulled from range, long in combat: still no card, as before.
- Other features: nothing else reads cardAt.
- Other addons: none found.
- Tests that encode it: none: bossbarmatrix's 18 older cells are unchanged.

## States (the matrix)
When the flag, the encounter and combat's event come, the spot, the letterbox.
Test: Tools/offline/bossbarmatrix.lua forever
Test: Tools/offline/bossbarmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| boss-card-bar | when=flag-first spot=bar letterbox=none | none | combatIn |
| boss-card-bar | when=flag-early spot=bar letterbox=none | none | combatIn |
| boss-card-bar | when=flag-early spot=bar letterbox=with-the-fight | none | combatIn |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: cards only. Whether the game really sends that order isn't known; read in the code.
Cost: one field written a pull.
