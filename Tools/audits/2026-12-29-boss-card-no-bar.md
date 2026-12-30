# Boss card: With no letterbox, Don't show (fix card)
Fix: the boss's card came with no letterbox up, though set not to
Found by: audit 2026-12-29 (the user picked it)
Code: Visions/CombatVision.lua: PullCard, CardBeforePull; Visions/Cards.lua: ns.Cards.NoBar
Clients: both
Base: 7cb91f07

## Before / after
- Before: it is fired by force, which skips that setting.
- After: it doesn't come; at the pull Entering combat's card plays in its place. A letterbox that comes up with the fight counts (asked again after 0.1 s).

## Who relies on the old behavior
- Players: who set both rows (the bar isn't the boss card's default spot)
- Other features: Entering combat's card
- Other addons: none found.
- Tests that encode it: none

## States (the matrix)
When (pull, already in combat, targeted before), the spot, the letterbox (up, none, with the fight).
Test: Tools/offline/bossbarmatrix.lua forever
Test: Tools/offline/bossbarmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| boss-card-bar | spot=bar letterbox=none | boss | * |
| boss-card-bar | when=target spot=bar letterbox=with-the-fight | boss | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a setting now does what it says. In game (q5b90, Forever): a fight's own letterbox counted as up after 0.055 s, of the 0.1 s allowed.
Cost: one look a pull; one timer when no letterbox is up.
