# Profile import: a setting that's gone, not a newer version's (fix card, B220)
Fix: importing a profile shared from v2.1.74 with the /cine why window's Sort by status on said a setting was from a newer Cinematic.
Found by: release review 2026-12-26
Code: Profiles/Share.lua: ns.ReadSharedProfile
Clients: both
Base: b890eac7

## Before / after
- Before: "1 settings from a newer Cinematic will be skipped". After: nothing said; the setting (gone since v2.1.75) is left out as before.

## Who relies on the old behavior
- Nobody. A setting that is a newer version's is still counted.

## States (the matrix)
Sort by status on, off or not in the code; a newer version's setting beside it or not; an old code or a new one.
Test: Tools/offline/sharewhysortedmatrix.lua forever
Test: Tools/offline/sharewhysortedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| share-why-sorted | sorted=on other=known | without it; 1 skipped | without it; 0 skipped |
| share-why-sorted | sorted=off other=known | without it; 1 skipped | without it; 0 skipped |
| share-why-sorted | sorted=on other=newer | without it; 2 skipped | without it; 1 skipped |
| share-why-sorted | sorted=off other=newer | without it; 2 skipped | without it; 1 skipped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one line of the import window.
