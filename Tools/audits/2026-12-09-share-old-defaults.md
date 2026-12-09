# Share: a profile code from before 2026-12-09's defaults imports as its maker had it (fix card)
Fix: a shared code leaves out the settings equal to its maker's defaults; one made before Smart Style's rows, the Icons tab's rows and the Discovered and Zone cards changed their defaults imported with the new ones
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38)
Code: Profiles/Share.lua: ns.ExportProfile, ns.ReadSharedProfile; Migrations.lua: ns.OldDefaultsForImport (SmartRowsPin, shared with ns.SmartRowsOldForOld)
Clients: both
Base: e82f4e27

## Before / after
- Before: a friend's code from an older Cinematic, imported now: Smart Style's rows unticked (no target arrow), no enemy class, tank or healer icons on nameplates, the Discovered and Zone cards on, a Normal NPC row named Fade non elite. The friend had none of that.
- After: what the old code left out comes in as its old default, as saved profiles got it at the update; a code made from now on (defaultsSince) imports as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ReadSharedProfile ExportProfile SmartRowsOldForOld`, every hit read.)
- Players: only importers of a code made before this update. Their own profiles, backups and the live settings are untouched (the migrations already ran).
- Other features: the camera trigger share (its own format, no such keys); Backups (not shared codes).
- Other addons: none.
- Tests that encode it: Tools/offline/sharepack.lua, npcwordmatrix.lua, cooldownoldshare.lua, cooldownlinesmatrix.lua, castplateprofilematrix.lua (their codes carry or leave out other keys: unchanged); smartdefaults.lua (SmartRowsOldForOld: the same pin, moved to SmartRowsPin).

## States (the matrix)
The code made before (no defaultsSince) or now; the group (Smart Style's target arrow, the enemy class icons, the Discovered card, the Normal NPC row's name); the code leaving it out or holding its maker's pick; both clients.
Test: Tools/offline/shareolddefaultsmatrix.lua forever
Test: Tools/offline/shareolddefaultsmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| share-old-defaults | made=before group=smart code=out | * | as made |
| share-old-defaults | made=before group=icons code=out | * | as made |
| share-old-defaults | made=before group=cards code=out | * | as made |
| share-old-defaults | made=before group=names code=out | * | as made |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: imports only, once per import (a few dozen keys pinned). An old code of a built-in profile (exported against its base, not the defaults) gets the old defaults too, as it got the new ones before. A dev build's code made between c4fec265 and this has no marker and imports with the old defaults: none released. Not proven offline: a real old code pasted in game (the matrix builds them with PackShared).
