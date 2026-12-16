# Cooldown ring and Tracking watchers: the event's unit compared with "player" while secret (fix card, Group D hits)
Fix: two handlers compared an event's unit with "player" with no secret check (found by Tools/offline/secretlint.py); each now skips a secret unit
Found by: secretlint.py 2026-12-16 (Tools/audits/2026-12-16-secret-ratchet.md), rule retail.events.secret-unit-arg
Code: UI/CooldownRing.lua watcher OnEvent; UI/Tracking.lua changeWatcher OnEvent
Clients: both
Base: 38f97ed2

## Before / after
- Before: a secret unit reached `unit ~= "player"` (CooldownRing) or `unit == "player"` (Tracking); the compare of a secret can raise. No secret unit was seen on these events (UNIT_AURA, absorb and cast are registered for "player" only; Tracking's fallback registers UNIT_AURA for every unit).
- After: a secret unit returns first and logs once under 'safety' ("Drain ring events", "Tracking change events"). Plain units, "player", "party1": same as before, tested.
- SKIP only. State not given back for a secret unit (as today, the compare stopped the handler at the same line): the ring's cast time and its Update, Tracking's "changed" mark; both are redone by the next plain event.

## Who relies on the old behavior
- Players: none; settings and profiles untouched. Tests that encode it: none.

## States (the matrix)
Handler x event x unit kind, both clients.
Test: Tools/offline/eventunitsecret.lua forever
Test: Tools/offline/eventunitsecret.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eventunitsecret | handler=13-CooldownRing unit=secret | used | skipped |
| eventunitsecret | handler=13-Tracking unit=secret | used | skipped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one issecretvalue call per event before a compare; a secret unit only. Cost: one call per UNIT_AURA / absorb / cast event of the player (Tracking: per aura event), no garbage.
