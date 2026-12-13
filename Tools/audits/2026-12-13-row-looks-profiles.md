# Profiles: a nameplate row's Look saved, shared and reset with its profile (fix card)
Fix: the Nameplates rows' Looks (bar texture, border, font, size, outline, shadow, fade, level box) were in no profile: one's stayed on as another was loaded
Found by: audit 2026-12-13
Code: Core.lua: ns.MarkRowDefault, ns.MarkLookKey (new); Plates/PlateRowLook.lua: its two tables made with Style left out too; Profiles/Profiles.lua: OwnPlateSetting (new), PlateChanges (was CastPlateChanges), ns.ResetAddon; Migrations.lua: ns.RowLooksIntoProfiles (new)
Clients: both
Base: bee093ec

## Before / after
- Before: a row's Look stayed on when you switched profile, and a change there changed it everywhere. Reset profile left it on, exports and backups left it out, "(changed)" missed it.
- After: it's the profile's, as every other setting. At the update each profile, reset point and backup gets the Looks in use, so whatever is loaded next looks as it did; from then on each keeps its own.

## Who relies on the old behavior
(`python -I Tools/audit.py refs MarkRowDefault EachRowSetting ProfileChanged PLATE_LOOK_DEFAULTS`, every hit read.)
- Players: the Looks they have now stay on every profile (the update). Reset profile takes them off now, unless a reset point has them. A built-in with Looks on says "(changed)". A code someone shares, made before this, brings no Looks; yours no longer stay on it.
- Other features: MarkRowDefault's other callers: /cine find now finds these settings, the Studio's rows ask it for other settings only, Customize's choices change none of them. Reset Settings drops them from the built-ins, as before.
- Other addons: none.
- Tests that encode it: none (rowlookfollowsmatrix, platekindcolors, platequick set them live only).

## States (the matrix)
Profiles: Style loaded or left out, whose Look, a word or a number, set or not, and switching, export, an older code, backup, Reset profile, "(changed)", Reset Settings.
The update: Style loaded or left out, Looks in use or none, one lying unused in the copy, and what's loaded after it: a profile used, a built-in never used, one under its old name, your own, a reset point, a backup, a deleted profile. No cell may change there.
Test: Tools/offline/rowlookprofilematrix.lua forever
Test: Tools/offline/rowlookprofilematrix.lua retail
Test: Tools/offline/rowlookupdatematrix.lua forever
Test: Tools/offline/rowlookupdatematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| row-look-profiles | own=set path=carry | mine | none |
| row-look-profiles | own=set path=reset | mine | none |
| row-look-profiles | own=set path=lost | none | mine |
| row-look-profiles | own=set path=export | none | mine |
| row-look-profiles | own=set path=backup | none | mine |
| row-look-profiles | own=set path=oldstring | none skipped=1 | mine skipped=0 |
| row-look-profiles | own=set path=changed | changed=no | changed=yes |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: it's every profile switch, for players with a row Look set; the update is pinned for each place a profile loads from. Not checked in game: plates redrawn right after a switch (up to 2 seconds late until perf/plate-looks-on is merged).
