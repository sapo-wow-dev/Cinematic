# Share: an old profile code no longer warns about skipped settings with Visions left out (fix card)
Fix: importing a code from before 2026-12-09 with Visions left out said "2 settings from a newer Cinematic will be skipped": the Discovered and Zone card settings the update filled in, which this copy hasn't
Found by: audit 2026-12-09 (review of ns.OldDefaultsForImport)
Code: Migrations.lua: ns.OldDefaultsForImport
Clients: both
Base: e09c5637

## Before / after
- Before: Visions left out (Visions > General), a friend's code from before 2026-12-09 imported: the window said 2 settings from a newer Cinematic would be skipped (3 if the code held the Discovered card), though the code came from an older one and nothing of the friend's was lost.
- After: only filled where this copy has the setting (ns.DEFAULTS): no false line; a code holding the Discovered card still says 1 skipped (that setting really isn't in this copy). With every part loaded, nothing changes.

## Who relies on the old behavior
(`python -I Tools/audit.py refs OldDefaultsForImport KnownProfileSetting`, every hit read.)
- Players: only importers of a code from before 2026-12-09 with a part left out. The filled settings were skipped anyway, so the imported profile is the same; only the count and its line change.
- Other features: Profiles/Share.lua ReadSharedProfile (its only caller); Dev/Prerelease.lua reads KnownProfileSetting (unchanged).
- Other addons: none.
- Tests that encode it: Tools/offline/shareolddefaultsmatrix.lua (extended: the left dimension; every old cell unchanged).

## States (the matrix)
The code made before or now; the group (Smart Style's target arrow, the enemy class icons, the Discovered card, the Normal NPC row's name); the code leaving it out or holding its maker's pick; Visions in or left out (a stand-in: its two card defaults taken away for the cell); both clients.
Test: Tools/offline/shareolddefaultsmatrix.lua forever
Test: Tools/offline/shareolddefaultsmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| share-old-defaults | made=before left=visions group=cards code=out | not here; 2 skipped | not here |
| share-old-defaults | made=before left=visions group=cards code=picked | not here; 2 skipped | not here; 1 skipped |
| share-old-defaults | made=before left=visions group=smart | as made; 2 skipped | as made |
| share-old-defaults | made=before left=visions group=icons | as made; 2 skipped | as made |
| share-old-defaults | made=before left=visions group=names | as made; 2 skipped | as made |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: imports only, the count line. The left-out part is a stand-in offline (its defaults taken away), not a real load with loadVisions false. Not changed: a code's own setting of a left-out part still counts as "from a newer Cinematic" (the line's wording, not this fix). Cost: one small closure per import.
