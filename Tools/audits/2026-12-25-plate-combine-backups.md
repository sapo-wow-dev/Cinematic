# Nameplates: a restored backup keeps First one wins (fix card)
Fix: backups and deleted profiles from before the update weren't told to keep First one wins.
Found by: release review v2.1.74
Code: Migrations.lua: ns.PlateCombineOffForOld
Clients: both
Base: c497b79c

## Before / after
- Before: restoring one, overlapping Smart rules combined, and its plates looked different from when it was saved.
- After: it restores with First one wins, as the live settings, profiles and reset points already did.

## Who relies on the old behavior
- Players: the update isn't out yet, so none.
- Other features: Profiles/Backups.lua restores what is saved; Share.lua has its own line for old codes.
- Tests that encode it: platetypes.lua (live and a saved profile): unchanged.

## States (the matrix)
Where the settings are kept, and whether they already say it.
Test: Tools/offline/platecombineoldmatrix.lua forever
Test: Tools/offline/platecombineoldmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-combine-old | store=backup saved=nothing | combine | first wins |
| plate-combine-old | store=deleted saved=nothing | combine | first wins |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one key per saved copy, once ever.
