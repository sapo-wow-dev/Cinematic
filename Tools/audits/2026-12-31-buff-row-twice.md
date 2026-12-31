# Buff running out: a buff saved twice keeps both when switched (fix card)
Fix: a buff on the list twice, by ID and by name in another case, or on both old lists that way, lost one of the two when its row was switched
Found by: release review (v2.1.83, 2026-12-31); the user picked it at the review
Code: UI/ShowPages.lua: BuffRows
Clients: both
Base: a9e06ad8

## Before / after
- Before: one row, holding only the first one's entries. Its switch took both off and put back only those, so with the ID left alone the buff's other ranks no longer counted.
- After: the row holds every entry of that buff, and its switch moves them all.

## Who relies on the old behavior
(`python -I Tools/audit.py refs buffEndingNever BuffRows TakeOut`)
- Players: none. The one list is new in v2.1.83; looking at the page still writes nothing.
- Other features: BuffRows is the page's own; UI/BuffEnding.lua reads the saved text, whose format is the same.
- Other addons: none (Support/: 0).
- Tests that encode it: none; showpagesmatrix's "one on both, switched on: just Always" (the same word on both) is kept.

## States (the matrix)
Where it's saved (Always, Never, both), how (once, ID and name, ID and name in another case, two cases), what's clicked (nothing, the switch, twice, Remove).
Test: Tools/offline/buffrowtwicematrix.lua forever
Test: Tools/offline/buffrowtwicematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| buff-row-twice | on=always saved=idcase click=switch | * | * |
| buff-row-twice | on=always saved=idcase click=twice | * | * |
| buff-row-twice | on=never saved=idcase click=switch | * | * |
| buff-row-twice | on=never saved=idcase click=twice | * | * |
| buff-row-twice | on=both saved=idcase click=switch | * | * |
| buff-row-twice | on=both saved=idcase click=twice | * | * |
| buff-row-twice | on=always saved=case click=switch | * | * |
| buff-row-twice | on=always saved=case click=twice | * | * |
| buff-row-twice | on=never saved=case click=switch | * | * |
| buff-row-twice | on=never saved=case click=twice | * | * |
| buff-row-twice | on=both saved=case click=switch | * | * |
| buff-row-twice | on=both saved=case click=twice | * | * |
| buff-row-twice | on=both saved=idname click=switch | * | * |
| buff-row-twice | on=both saved=idname click=twice | * | * |

(The * rows: one of the two entries, to both; the pins say each cell's own.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a buff saved twice, which takes a hand-typed ID, New buff's Except carried over, or a shared code. Cost: none while playing; the page's own paint, one small loop per doubled buff.
