# Name Style: numbers and on/off values kept on import and restore (fix card)
Fix: an imported profile or a restored backup lost Name Style's numbers and on/off settings (size, outline, shadow, opacity...)
Found by: audit 2026-12-13
Code: Profiles/Profiles.lua: ns.KnownProfileSetting; Plates/NameRowLook.lua: ns.NameValueFits (new)
Clients: both
Base: 3c9ad4fb

## Before / after
- Before: these settings start as the word "inherit", and only a value of the default's type was taken, so a number or an on/off was dropped, with "settings from a newer Cinematic will be skipped".
- After: a value of the kind the setting holds is taken, and "inherit".

## Who relies on the old behavior
(`python -I Tools/audit.py refs KnownProfileSetting`, every hit read.)
- Players: none lose anything. Backups and codes made before already hold the values, so restoring or importing one again brings them.
- Other features: Share.lua's import, Backups.lua's restore, Dev/Prerelease.lua's share check (now fails on a setting the import refuses; it left those out).
- Other addons: none.
- Tests that encode it: shareshape.lua, padstashshapematrix.lua and importrowalphamatrix.lua read other settings, unchanged.

## States (the matrix)
Every Name Style setting, on Default, on a kind's row and on Recent allies' (Forever), with a value of its kind, "inherit", or a wrong kind.
Test: Tools/offline/nameinheritsharematrix.lua forever
Test: Tools/offline/nameinheritsharematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| name-inherit-share | value=own | refused | taken |
| name-inherit-share | value=inherit | refused | taken |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: it only lets more in, on an import or a restore. A wrong kind of value is refused as before. Not checked in game.
