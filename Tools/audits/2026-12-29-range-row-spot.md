# Range Vision: a kept icon row and the looks under you (fix card)
Fix: for a player whose icon row under you was kept in place by v2.1.81, the halo, reticle and other looks sat 20+ px too far right (B313)
Found by: release review v2.1.81
Code: Visions/RangeHint.lua: Place, PlaceMark; Visions/RangeMarks.lua: Line, DrawFamily; Visions/RangeLooks.lua: MakeRig, Rig
Clients: both
Base: 240b794e

## Before / after
- Before: v2.1.81 moved the whole frame right by half the row, so the icons stayed put. The looks moved with it, and so did an icon alone
  (Always beside Out of range, or the second one taken off).
- After: the looks stand on the saved spot again, and the first icon up is on it with the rest to its right, as before v2.1.81.
  A row the player moves is centered on its spot, as in v2.1.81.

## Who relies on the old behavior
- Players: only those with two or more icons under you from before v2.1.81 who haven't moved them since. New rows: no change.
- Other features: Shoulder Cam's Frames follow you moves the frame, and the spot goes with it. The page's Left / right and Edit Mode as they were.
- Other addons: none.
- Tests that encode it: rangerowkeep.lua (the frame is right of the spot, the page's numbers): passes as it was.

## States (the matrix)
When the two icons show (both always, the first or the second only out of range, the second taken off), a kept row or not, far or in range.
Test: Tools/offline/rangerowspotmatrix.lua forever
Test: Tools/offline/rangerowspotmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-row-spot | nudge=kept row=both | looks 20, first 1, second 38 | looks 0, first 0, second 37 |
| range-row-spot | nudge=kept row=first out range=far | looks 20, first 1, second 38 | looks 0, first 0, second 37 |
| range-row-spot | nudge=kept row=first out range=in | looks 20, second 20 | looks 0, second 0 |
| range-row-spot | nudge=kept row=second out range=far | looks 20, first 1, second 38 | looks 0, first 0, second 37 |
| range-row-spot | nudge=kept row=second out range=in | looks 20, first 20 | looks 0, first 0 |
| range-row-spot | nudge=kept row=single | looks 20, first 20 | looks 0, first 0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a kept row changes. Not proven in game: how it looks.
Known: the page's preview draws the row centered, as it did.
Cost: one 1x1 frame, placed only as the spot changes; one setting read a draw.
