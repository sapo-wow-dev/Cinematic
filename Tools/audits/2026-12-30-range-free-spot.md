# Range Vision: a dragged distance clears the debuffs, nudged debuffs still count (fix card)
Fix: on the nameplate, a distance or icon dragged to a spot of its own lay on the debuffs; so did Above, and the beacon, once the debuffs were moved down on the Layout tab
Found by: player case (Papyrus, Discord, 2026-12-30: "< 5 m" on the debuffs, on a version with e3ba5472's fix)
Code: Visions/RangeMarks.lua: StillOver, PlateRow, FreeRow, PlatePlace, Reach, RowChanged
Clients: both
Base: 8c08f915

## Before / after
- Before: a dragged spot stayed put whatever landed there. Debuffs moved down by 1 px or more were taken as no longer over the bar.
- After: a dragged spot over the bar goes just over the debuffs while it would lie on them, as far across as it was put, and back
  as they go. Debuffs moved down count until the marks clear them where they stand.

## Who relies on the old behavior
- Players: a dragged spot moves only while it would touch debuffs. Beside, below, on the bar, or clear of them: where it was put.
- Other features: the beacon asks the same rows (RangePlateOver), so it clears nudged debuffs too. The arrows don't.
- Other addons: none.
- Tests that encode it: rangeplaterows (free at the bar's middle: still; debuffs 40 down: the bar), both kept.

## States (the matrix)
Where it was dragged (under, on, just over, higher, far over the bar; left, middle, past its end), the distance alone or with an
icon, how many debuffs, landing before or after or gone again; how far the debuffs were moved, what they hang on, their side; the name over or in the bar.
Test: Tools/offline/rangefreespotmatrix.lua forever
Test: Tools/offline/rangefreespotmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-free-spot | y=22 | where you put it, ON THE DEBUFFS | just over the debuffs |
| range-free-spot | y=60 | where you put it, ON THE DEBUFFS | just over the debuffs |
| range-nudged-debuffs | marks=dragged row=four | at rest, ON THE DEBUFFS | over the debuffs |
| range-nudged-debuffs | nudge=-1 row=four | at rest, ON THE DEBUFFS | over the debuffs |
| range-nudged-debuffs | nudge=-10 row=four | at rest, ON THE DEBUFFS | over the debuffs |
| range-nudged-debuffs | nudge=-20 row=four | * | over the debuffs |
| range-dragged-layout | nudge=30 | where you put it | lifted |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a dragged spot on the nameplate, or debuffs moved down on the Layout tab, and only with debuffs up. Not proven offline: the
game's real row and bar sizes, and the perch frame hung on the row in a fight.
Cost: a few reads as the target's plate is hung and as its debuff row changes size, for a dragged spot over the bar only; one small
frame, made the first time; nothing each frame.
