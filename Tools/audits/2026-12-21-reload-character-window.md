# Reload: the character window comes back on Retail and Classic Era (fix card)
Fix: B117, the character window was dropped from the reload restore on every client; only Forever has the taint.
Found by: release v2.1.70
Code: QoL/Reload.lua: WINDOWS
Clients: both
Base: e902261c

## Before / after
- Before: after a /reload on Retail or Classic Era the character window stays closed.
- After: it reopens there; Forever still skips it (B115 taint).

## Who relies on the old behavior
- Players: Forever unchanged. Others get the window back.
- Tests that encode it: Tools/offline/reload.lua (two checks, changed below).

## States (the matrix)
Client only: forever / retail. Test: Tools/offline/reload.lua forever, retail (pinned per client).

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/reload.lua | restore calls ToggleCharacter / list has no character window | never | retail only | user, 2026-12-21, "OK, change them" (relayed by the release session) |

## Risk
low: Forever path unchanged; retail restore not tried in game.
