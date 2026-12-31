# Range Vision: a distance moved off its side clears the debuffs (fix card)
Fix: on the nameplate, a distance or icon moved over the debuffs with Left / right and Up / down lay on them for On it, Right, Left and Below; Above moved down did too (B332)
Found by: player case (Papyrus, Discord, 2026-12-30: "it still doesn't move")
Code: Visions/RangeMarks.lua: RowFor, FreeRow, PlatePlace, Reach, RowChanged
Clients: both
Base: c30b1389

## Before / after
- Before: only Above and a dragged spot looked at the debuffs. Above moved down 7 px or more went onto them.
- After: wherever they were moved, over the bar and on the debuffs: just over them, as far across as they were, and back as they go. Above moved down stops on top of them, and one moved down onto the bar stays there.

## Who relies on the old behavior
- Players: moved marks change only while they would touch debuffs. Not moved, beside, below, on the bar: as before.
- Other features: the beacon asks PlateRow itself, unchanged.
- Other addons: none.
- Tests that encode it: rangeplaterows, range-free-spot (dragged): kept.

## States (the matrix)
The side, how far up or down and across, the distance alone or with an icon, one debuff or four, landing before or after or gone again.
Test: Tools/offline/rangefreespotmatrix.lua forever
Test: Tools/offline/rangefreespotmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-moved-sides | side=on y=24 x=-60 marks=distance row=one lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=-60 marks=distance row=one lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=-60 marks=distance row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=-60 marks=distance row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=0 marks=distance row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=0 marks=distance row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=60 marks=distance row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=60 marks=distance row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=-60 marks=icon row=one lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=-60 marks=icon row=one lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=60 x=-60 marks=icon row=one lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=60 x=-60 marks=icon row=one lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=-60 marks=icon row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=-60 marks=icon row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=60 x=-60 marks=icon row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=60 x=-60 marks=icon row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=0 marks=icon row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=0 marks=icon row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=60 x=0 marks=icon row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=60 x=0 marks=icon row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=60 marks=icon row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=24 x=60 marks=icon row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=60 x=60 marks=icon row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=on y=60 x=60 marks=icon row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=right y=24 x=-60 marks=distance row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=right y=24 x=-60 marks=distance row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=right y=24 x=-60 marks=icon row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=right y=24 x=-60 marks=icon row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=left y=24 x=60 marks=distance row=one lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=left y=24 x=60 marks=distance row=one lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=left y=24 x=60 marks=distance row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=left y=24 x=60 marks=distance row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=left y=24 x=60 marks=icon row=one lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=left y=24 x=60 marks=icon row=one lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=left y=24 x=60 marks=icon row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=left y=24 x=60 marks=icon row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=below y=60 x=-60 marks=distance row=one lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=below y=60 x=-60 marks=distance row=one lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=below y=60 x=-60 marks=distance row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=below y=60 x=-60 marks=distance row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=below y=60 x=0 marks=distance row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=below y=60 x=0 marks=distance row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=below y=60 x=60 marks=distance row=four lands=before | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=below y=60 x=60 marks=distance row=four lands=after | where you put it, ON THE DEBUFFS | over the debuffs |
| range-moved-sides | side=above y=-24 marks=distance lands=before | * | where you put it |
| range-moved-sides | side=above y=-24 marks=distance lands=after | * | where you put it |
| range-moved-sides | side=above y=-24 marks=icon lands=before | * | over the debuffs |
| range-moved-sides | side=above y=-24 marks=icon lands=after | * | over the debuffs |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only marks moved off a side, with debuffs up. Not proven offline: the game's real sizes with the level box, elite mark and marker (Right and Left count their widths), in a fight.
Cost: a few reads as the target's plate is hung and as a row changes size, only for marks moved up over the bar; nothing each frame.
