# Quick recast: the Interact key by an NPC (fix card)
Fix: with Quick recast and the Interact key casting too, the key cast again just after a right-click cast by an NPC, rather than interacting
Found by: v2.1.84's code audit 2026-12-31 (B352)
Code: Camera/Camera.lua: the cast button's PreClick, miss.OnSpell, the key watch
Clients: both
Base: 0b7294a0

## Before / after
- Before: any cast from our button gave the Interact key the quick recast, though something to interact with was near.
- After: only a cast made with nothing near does (and the casts over it, when the bobber may be the pick). By an NPC the key interacts.

## Who relies on the old behavior
- Players: a recast with the Interact key in open water stays, after a right-click cast too.
- Other features: none; miss.castOurs had this one reader.
- Tests that encode it: none (Tools/offline/fishrecast.lua has no Interact key; passes).

## States (the matrix)
Our button's cast or your own, something near at the click, near now, the first cast or one over it, within Quick recast's time or after, client.
Test: Tools/offline/fishinteractmatrix.lua forever
Test: Tools/offline/fishinteractmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| fish-interact | cast=ours at=near late=no | cast | interact |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: both options are off by default. Not proven offline: the bobber as the soft pick at a recast click (taken from the game's behavior as the code already had it).
