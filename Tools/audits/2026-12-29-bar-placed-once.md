# Close the gaps: a cooldown bar placed once a frame while nothing changed (fix card)
Fix: each time the game lays a cooldown bar out, all its icons were worked out and placed again, several rounds in a pull's frame.
Found by: /perf 2026-12-29 (Tools/perf/reports/forever-2026-12-29-0742.md: 852 placings in 120 s, 0.29 ms each)
Code: Frames.lua: shownIn.SameAsLaid, NoteLaid, StandsAs, LaidOutFn, ReadPoint
Clients: both
Base: 35f34219

## Before / after
- Before: frames may drop as a fight starts; the icons were in the right place.
- After: the same places. A bar laid out again in the same frame with the same icons, each with the same place, spell, shown and faded, is left. ns.perfOld.barRelaid: as before.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: ready icons and the slide (UpdateReadyOnly) make whole passes of their own, unchanged.
- Other addons: a bar without the game's own icon list is placed each time, as before.
- Tests that encode it: cdmlayouthook, cdmbarlayoutmatrix, centerbar (unchanged).

## States (the matrix)
six layouts in one frame, one thing changed before the third: nothing, an icon gone, new, swapped, hidden, another spell, wider places, Edit Mode opened. Old and new compared in the test after every layout, a pass later and slid to rest; and the next frame.
(Its own old against new, no cells for the card tool: python -I Tools/offline/run.py Tools/offline/cdmlayouthook.lua)
Test: Tools/offline/cdmbarlayoutmatrix.lua forever
Test: Tools/offline/cdmbarlayoutmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low (followtest rounds, run qd905: every icon in the same place, old and new): an icon given another spell in the same frame while the game keeps its number secret is noted at the next ready pass, not in that frame; its place is the same. Not proven offline: a real pull (followtest rounds, pull).
