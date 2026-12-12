# Enemy nameplates in dungeons and raids, in CineMode: test ledger
Goal: CineMode shows enemy nameplates in dungeons as the Nameplates page says, yours off in the game too.
Code: Effects.lua (ns.plates.ENEMY_CVARS). Fix card Tools/audits/2026-12-12-dungeon-enemy-plates.md.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| D1 | Yours off, CineMode on in a real dungeon: nameplateShowEnemies held at 1? | forever | YES | q7589 |
| D2 | The target's enemy plate there: up, and seen? | forever | YES, alpha 1, bar, name and level in the shot | q7589 |
| D3 | Friendly plate settings there: unmoved by the fix? | forever | YES (held off, as before) | q7589 |
| D4 | CineMode off: yours back, the plate gone? | forever | YES | q7589 |

## Plan tree
D2 yes -> done, commit. D2 no plate -> another setting holds enemy plates off there (the log's settings line). D2 a plate at alpha 0 -> a row's fade, not the setting.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| before | 2026-12-12 | qeef9 (the Range Vision test, skipped) | the bug: 0 from 10:42:36 on in The Hall of Thanes | - |
| 1 | 2026-12-12 | q7589 dungeonplates realenemies, The Hall of Thanes | D1-D4, 4 pass, 0 errors | none. A fight, a raid and retail not seen in game |

The test's own fault in q7589: it read the settings CineMode held as the user's
and put those back (friendly NPCs, pets, minions 1 -> 0; enemies 0 -> 1). Now
read and written through savedCVars (Own, SetOwn), dungeonenemykit.lua starts
in CineMode and checks yours come back; put right once at login
(ns.DungeonPlatesRepair). To check: the log's "put right" lines after a /reload.
