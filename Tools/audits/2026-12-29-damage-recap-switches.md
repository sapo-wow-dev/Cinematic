# Damage Vision: the recap follows the switches over its page (fix card)
Fix: "<boss> down" came with Enable Visions off, or out of CineMode where not allowed
Found by: audit 2026-12-29 (the user picked it)
Code: Visions/DamageVision.lua: Queue, RunPending
Clients: both
Base: 7cb91f07

## Before / after
- Before: the recap read the page's own tick alone.
- After: as the ladder: Enable Visions and Allow outside CineMode count.

## Who relies on the old behavior
- Players: who has Allow outside CineMode off and kills a boss out of CineMode: no recap now, as the ladder
- Other features: none
- Other addons: none found.
- Tests that encode it: bossendmatrix.lua (card 2026-11-22-visions-damage-boss-end.md): kept

## States (the matrix)
The boss's name, the result, the recap row, the switches.
Test: Tools/offline/bossendmatrix.lua forever
Test: Tools/offline/bossendmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| damage-boss-end | switches=visions-off result=win recapRow=on | * | recap=none |
| damage-boss-end | switches=outside-cine result=win recapRow=on | * | recap=none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: someone may be used to recaps out of CineMode with that tick off. Turned off between the kill and the recap: by reading, not in the matrix.
Cost: one setting asked a boss's end.
