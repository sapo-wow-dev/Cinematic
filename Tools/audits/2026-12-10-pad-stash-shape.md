# Profiles: the gamepad's kept values from an import only in their own shape (fix card)
Fix: padStash (the other input's portrait, PRD and Frames follow you values, a profile list since 45a891a4) was taken from an import or a backup in any shape; a side, its rows or a row list that isn't a table made the gamepad UI's swap error at load and at every switch, and a value of another kind was written live
Found by: checkup 2026-12-10 (Profiles/Profiles.lua KnownProfileSetting, from 45a891a4)
Code: Profiles/Profiles.lua: ns.ProfileTableShaped (padStash)
Clients: both (the swap runs on WoW Forever; the check is the import's, both)
Base: 67d5bf39

## Before / after
- Before: a share code or backup whose padStash was malformed was taken; on Forever the gamepad UI swap then errored each time.
- After: that list is refused (the rest of the import still comes in), as a list of the wrong shape is for the other lists.

## Who relies on the old behavior
(`python -I Tools/audit.py refs padStash ProfileTableShaped KnownProfileSetting`.)
- Players: their own saved padStash is made by Take (booleans in rows, numbers and booleans in keys): taken as before.
- Other features: ReadSharedProfile, backups' restore (KnownProfileSetting); PadValuesSwap reads it.
- Other addons: none.
- Tests that encode it: importrowalphamatrix (other lists, unchanged); welcomeforever padvalues (saved padStash, Take's shape).

## States (the matrix)
The stash empty, as Take makes it (one side or both), or one part of the wrong kind (a side, rows, a row list, a row's value, keys, a key's value).
Test: Tools/offline/padstashshapematrix.lua forever
Test: Tools/offline/padstashshapematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| pad-stash-shape | stash=side | taken | refused |
| pad-stash-shape | stash=rows | taken | refused |
| pad-stash-shape | stash=list | taken | refused |
| pad-stash-shape | stash=row | taken | refused |
| pad-stash-shape | stash=keys | taken | refused |
| pad-stash-shape | stash=value | taken | refused |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only malformed lists change; Take's own shape is taken (pinned). Cost: a walk of a few small tables per import or restore.
