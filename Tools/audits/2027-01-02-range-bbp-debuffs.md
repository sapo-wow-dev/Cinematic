# Range Vision: the distance and icons clear Better Blizz Plates' debuffs (fix card)
Fix: with Better Blizz Plates' own debuffs on, the nameplate's distance and spell icons set to Above lay on those debuffs (B358)
Found by: player case (Papyrus, Discord, 2027-01-02, a screenshot; seen here too, run q6422)
Code: Visions/RangeMarks.lua: TheirRow, RowFor, PlatePlace, BoxOf, ns.RangePlateTheirs; Support/BetterBlizzPlates.lua: OwnDebuffs, OnBound
Clients: both
Base: 016e9728

## Before / after
- Before: the marks only knew the game's own debuff row, which BBP empties, so they stood on the bar, on BBP's icons.
- After: they hang over BBP's row (its debuffs, or the buffs it stacks on them) and ride up as a debuff lands. With none up they are as high as before or a little higher, where BBP's row starts. The beacon goes over the marks, with one line of debuffs counted.

## Who relies on the old behavior
- Players: only those with BBP's debuffs on and Above. Up / down still moves the marks from there, so one who raised them by hand gets them that much higher.
- Other features: the beacon and the arrows ask PlateRow themselves, unchanged. Right, Left, On it, Below, a dragged spot: unchanged.
- Other addons: BetterBlizzPlates (its BindNameplateAuras is hooked, after it ran). Its fields read: bbpAuraSet, bbpWanted, bbpY, bbpRelTo, bbpApplied.
- Tests that encode it: rangeplaterows, range-free-spot: kept (no BBP there).

## States (the matrix)
BBP not in, in, its debuffs set up after ours, its buff row too, its debuffs switched off; the five sides; the distance alone or with an icon;
moved up, down or not; the name in or over the bar; a debuff up or none; a client with the template or without.
Test: Tools/offline/rangebbpmatrix.lua forever
Test: Tools/offline/rangebbpmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-bbp | bbp=in side=above frame=template | * | * |
| range-bbp | bbp=binds late side=above frame=template | * | * |
| range-bbp | bbp=buffs too side=above frame=template | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with BBP's debuffs on. Not proven offline: the real row's place, an icon's cooldown there, BBP's buff row empty (the confirm run), retail.
