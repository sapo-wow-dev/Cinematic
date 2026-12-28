# Range Vision: icons go with their target and their row (fix card)
Fix: an icon after one that was never made stayed up with its target gone, and faded out on the next enemy (B284)
Found by: audit 2026-12-28 (while fixing B270-B283)
Code: Visions/RangeMarks.lua: DrawFamily, RangeMarksNewTarget, the cooldown event
Clients: both
Base: a1af7dcd

## Before / after
- Before: Under you's second icon, up as the target was dropped, showed and faded on the next enemy though it wasn't due; removing its row faded it out late. The same on the nameplate and target frame when the first icon hadn't been up yet. Its cooldown and flash were skipped too.
- After: gone with its target or its row, its flash with it; its cooldown kept up to date.

## Who relies on the old behavior
- Players: none; an icon that shouldn't be there.
- Other features: none (the page's picture walks its icons with pairs already).
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Where (under you, nameplate, target frame), the first icon made or not, then the next enemy in range or out, or the row removed.
Test: Tools/offline/rangelefticonsmatrix.lua forever
Test: Tools/offline/rangelefticonsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-left-icons | place=You first=never-up then=next-in | fading on it | gone |
| range-left-icons | place=You first=never-up then=row-removed | fading on it | gone |
| range-left-icons | place=You first=up then=next-in | fading on it | gone |
| range-left-icons | place=You first=up then=row-removed | fading on it | gone |
| range-left-icons | place=Plate first=never-up then=next-in | fading on it | gone |
| range-left-icons | place=Plate first=never-up then=row-removed | fading on it | gone |
| range-left-icons | place=Frame first=never-up then=next-in | fading on it | gone |
| range-left-icons | place=Frame first=never-up then=row-removed | fading on it | gone |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only icons that aren't due. Not seen in game; the cooldown event isn't in the matrix.
Cost: the same loops, pairs in place of ipairs; no garbage.
