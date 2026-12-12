# Shared profiles: a Hover Group's reach and stay time must be numbers (fix card)
Fix: a shared profile whose Hover Group has a word where its Hover reach or Stays after mouseover number goes came in, then errored every frames pass with the mouse on that group
Found by: checkup 2026-12-12 (the code audit of 735f9a88); the user picked it
Code: Profiles/Profiles.lua: ns.ProfileTableShaped (hoverGroups)
Clients: both
Base: 9f55c167^

## Before / after
- Before: such a code was taken, groups and all. Only a hand-edited code can be like that: Cinematic writes numbers or nothing.
- After: its Hover Groups are left out, the rest of the profile comes in, as with any list of the wrong shape.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ProfileTableShaped KnownProfileSetting`, every hit read.)
- Players: none. ns.CopyHoverGroups and the page's sliders only ever write a number or nil for both.
- Other features: backups go through the same check; ours hold numbers.
- Other addons: none.
- Tests that encode it: shareshape.lua, shareshapematrix.lua: good groups still taken.

## States (the matrix)
In by a pasted code or a backup; each list's shapes. New here: both numbers right, a stay time that's a word or a table, a reach that's a word.
Test: Tools/offline/shareshapematrix.lua forever
Test: Tools/offline/shareshapematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| share-shape | value=groups-stay-string | taken | left out |
| share-shape | value=groups-stay-table | taken | left out |
| share-shape | value=groups-reach-string | taken | left out |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only codes Cinematic never writes. Once per import or restore.
