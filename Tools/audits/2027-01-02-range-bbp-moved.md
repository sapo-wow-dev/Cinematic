# Range Vision: a moved distance or icon clears Better Blizz Plates' debuffs (fix card)
Fix: with Better Blizz Plates' own debuffs on, a distance or icon dragged, or moved up over the bar off its side, lay on those debuffs
Found by: audit 2027-01-02
Code: Visions/RangeMarks.lua: Hanger, OwnRow, FreeRow, TheirRow, PlatePlace, ns.RangePlateTheirs; Support/BetterBlizzPlates.lua: OwnDebuffs
Clients: both
Base: 6d2eb4fb

## Before / after
- Before: only Above moved clear of them (72c6a9cd).
- After: a moved one rides up as a debuff lands. With none up it stays where it was put, or goes up to 3 over where the row starts if it reached lower: whether a debuff is up is the game's secret.

## Who relies on the old behavior
- Players: only with that addon's debuffs on, and marks moved over the bar. An icon that reached down over the bar stands higher all the time.
- Other features: Above, the beacon and the arrows: unchanged. Without that addon: unchanged.
- Other addons: BetterBlizzPlates, the same fields as before.
- Tests that encode it: rangefreespotmatrix, rangeplaterows: kept. rangebbpmatrix: its On it, 24 up, said it stays put (below).

## States (the matrix)
That addon not in, in, its debuffs set up after ours, its buffs too, its debuffs off; dragged or off each side; the distance or an icon with it; how far up; over the bar or beside it; the name in the bar or over it; a debuff up or none.
Test: Tools/offline/rangebbpmovedmatrix.lua forever
Test: Tools/offline/rangebbpmovedmatrix.lua retail
Test: Tools/offline/rangebbpmatrix.lua forever
Test: Tools/offline/rangebbpmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-bbp-moved | across=over bbp=in | * | higher, clear |
| range-bbp-moved | across=over bbp=binds late | * | higher, clear |
| range-bbp-moved | across=over bbp=buffs too | * | higher, clear |
| range-bbp | side=on y=24 frame=template | 24 off the bar's middle | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/rangebbpmatrix.lua | On it, moved 24 up, its debuffs on | 24 off the bar's middle | over the debuffs (44, the distance alone with one up) | the user, 2027-01-02: "Commit the working tree changes", asked about this change |

## Risk
low: only with that addon. Not proven offline: in the game, a moved one on its perch (two frames in a row hung on the debuffs; a refused one goes back on the bar), Retail.
