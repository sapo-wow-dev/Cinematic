# Unit frames: the name and bars level with the portrait when a bar's height is secret (fix card)
Fix: with a portrait shape, the name and bars could sit up to 16 too low beside the portrait, a dark box under it
Found by: player case 2026-11-23 (Tools/discord-inbox/2026-11-23-not-sure-what-causes-this-or-how-to-repo-668649), worked out 2026-12-12
Code: Style/UnitStyle.lua: BarTall (new), FitBars, PlacePlate
Clients: both (seen on forever)
Base: 4ff0d999

## Before / after
- Before: when the game kept the bars' heights secret as the frame was dressed, they counted as 0, so the rows were centered as if there were only the name: 6, 10 or 16 too low.
- After: the last height read is used. One never read leaves the rows at the game's own spot.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FitBars PlacePlate BarTall`.)
- Players: no one; it's a misplaced frame. Heights that can be read give the same place as before.
- Other features: the bridge, the plate and the numbers hang on the bars, and follow them.
- Other addons: none in Support/.
- Tests that encode it: none.

## States (the matrix)
The frame, a mana bar or none, which heights are secret, secret from the first fit or later, in a fight or not.
Test: Tools/offline/unitrowsmatrix.lua forever
Test: Tools/offline/unitrowsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| unit-rows | secret=both when=first | top -57 | top -41 |
| unit-rows | secret=both mana=shown | top -57 | top -41 |
| unit-rows | secret=both mana=none when=later | top -57 | top -47 |
| unit-rows | secret=health when=first mana=none | top -57 | top -41 |
| unit-rows | secret=health when=later mana=none | top -57 | top -47 |
| unit-rows | secret=health mana=shown | top -51 | top -41 |
| unit-rows | secret=power mana=shown | top -47 | top -41 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a bar whose height can't be read. With no mana bar and no height ever read, the rows start 6 higher than
centered. A bar the game resizes while its height is secret keeps its old one till it can be read. When the game makes
these heights secret out of a fight isn't known, and it hasn't been seen in our own game: run qa444 (Forever, 3 PASS) had
them readable throughout, rows level on your frame and the target's.
Not changed, same kind of read: SizePortrait, SlabOn (a slab theme's bar with a secret height).
Cost: a table read and write for each bar as a frame is dressed, nothing every frame, no garbage.
