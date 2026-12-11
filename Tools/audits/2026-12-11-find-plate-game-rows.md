# Find: aura and nameplate size land on Nameplate Style's new game rows (fix card)
Fix: none in code: c5331d43 put the game's own nameplate settings on Nameplate Style's tabs (a new Auras tab, the Nameplate size row), so /cine find's best match for three searches moved there. Declared and pinned as meant
Found by: checkup 2026-12-11 (findrankmatrix: 3 cells changed, none declared)
Code: Options.lua (the Nameplate Auras tab), Plates/PlateQuickPage.lua: ns.CreatePlateAurasPage; Style/PlateHealthStyle.lua (the game settings rows); UI/Find.lua's ranking unchanged
Clients: both
Base: c5331d43^

## Before / after
- Before: /cine find "aura" or "auras" opened the Buffs/debuffs page; "nameplate size" opened Plate Icons' Size row.
- After: "aura" and "auras" open Nameplate Style's Auras tab (which plates show buffs, debuffs and crowd control); "nameplate size" opens the game's own Nameplate size row (Game settings). The user 2026-12-11: "Meant, pin it (Recommended)".

## Who relies on the old behavior
- Players: anyone searching these words; "buffs" still lands on Buffs/debuffs.
- Other features: the search box and results window read the same ranking.
- Other addons: none.
- Tests that encode it: Tools/offline/findrankmatrix.lua's three pins (changed, below); findrank.lua doesn't pin these three.

## States (the matrix)
Every search findrank.lua and Dev/FindResultsTest.lua pin, and every synonym.
Test: Tools/offline/findrankmatrix.lua forever
Test: Tools/offline/findrankmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| findrank-top | query=aura | Buffs/Debuffs [Buffs/debuffs] (page) | Auras [Nameplate Auras] (page) |
| findrank-top | query=auras | Buffs/Debuffs [Buffs/debuffs] (page) | Auras [Nameplate Auras] (page) |
| findrank-top | query=nameplate_size | Size [Plate Icons] | Nameplate size [Game settings] |
## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/findrankmatrix.lua | query=aura, query=auras pins | Buffs/Debuffs [Buffs/debuffs] (page) | Auras [Nameplate Auras] (page) | the user 2026-12-11: "Meant, pin it (Recommended)" |
| Tools/offline/findrankmatrix.lua | query=nameplate_size pin | Size [Plate Icons] | Nameplate size [Game settings] | the user 2026-12-11: "Meant, pin it (Recommended)" |
| Tools/offline/findrankmatrix.lua | query=zone_card pin (moved later by 6f72f48d, Card Vision's Events tab re-layout: no cell of this card's window) | Zone [Card Vision] | Zone [Card Settings] | the user 2026-12-11: "Meant, pin it with mine (Recommended)" |

## Risk
low: where three searches' best match lands, on pages that do what the words say. Not proven offline: nothing (the index is built from the real pages offline). Cost: none (no code change).
