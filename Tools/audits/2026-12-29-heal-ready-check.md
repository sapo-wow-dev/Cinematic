# Heal Vision: Keep ready checks in sight off (fix card)
Fix: the ready check mark stayed on hidden members with Keep debuffs in sight on
Found by: audit 2026-12-29 (the user picked it)
Code: Visions/HealVisionFrames.lua: AddMember, Update
Clients: both
Base: 7cb91f07

## Before / after
- Before: the mark was found only for members faded whole.
- After: it fades with its member either way.

## Who relies on the old behavior
- Players: who turned the row off (on to start with)
- Other features: Outline, the parts
- Other addons: none found.
- Tests that encode it: healauras.lua passes as it was

## States (the matrix)
The row, Keep debuffs in sight, the member hidden or up; the page then turned off.
Test: Tools/offline/healreadymatrix.lua forever
Test: Tools/offline/healreadymatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| heal-ready | ready=off auras=on member=hidden | mark 1, page off 1 | mark 0, page off 1 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low. Raid-style frames only, as before.
Cost: one lookup a raid-style member a scan, one SetAlpha an update of it, only with the row off.
