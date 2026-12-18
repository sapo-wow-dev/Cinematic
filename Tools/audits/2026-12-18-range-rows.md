# Range Vision rows (2026-12-18)

Base: HEAD

## Before -> after
Three fixed copy slots and a Show in tab -> one row to start, "+ Add row" of any type (12 rows most), an x on
every row, Show in under each row and an All rows Show in, a Not running reason.

## Who relies on the old
Base rows keep their keys and defaults; the 13 Range Vision matrices show 0 changed cells on both clients
(rangekickrestmatrix is not a matrix). New keys: rangeCopy<slot>, rangeLook<slot>, the Sound 2 and 3 sound keys,
rangeAllAlways (default Always).

## States (the matrix)
Slot, what the row above holds (none, the same look, another), its own look: the verdict a row gets.
Test: Tools/offline/rangerowsmatrix.lua forever
Test: Tools/offline/rangerowsmatrix.lua retail

## Meant to change
New matrix: every cell is new (no old code has it).
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
OK'd by the user 2026-12-18 ("OK them").
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/rangelooks.lua | a row per place | all eight shown | one listed, all made | 2026-12-18 |
| Tools/offline/rangecopies.lua | copies, defaults, Duplicate/Remove | 3 copies | 17 slots, Add row, x | 2026-12-18 |
| Tools/offline/rangeresetmatrix.lua | reset cells | Self 2 and Sound looks | no look cells; new keys | 2026-12-18 |
| Tools/offline/rangerowskit.lua, Dev/RangeHintTest.lua | rows, copies steps | Show in tab, Duplicate | pills, Add row | 2026-12-18 |
| Tools/offline/rangecopiescost.lua | cost cases | no twelve-row case | twelve rows added | 2026-12-18 |

## Risk
medium: the Range Vision page layout changed for everyone; in game on Forever rangehint rows copies qa9a8 passes (81);
not proven on Retail in game.
