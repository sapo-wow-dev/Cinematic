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

## Your target's name there, out of fights (2026-12-26)
Fix card Tools/audits/2026-12-26-dungeon-target-name.md. The user's screenshots, retail, Windrunner Spire: a bar with no
name till the fight. Offline: dungeontargetnamematrix.lua (480 cells a client), dungeontargetnamekit.lua (this step).

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| D5 | UnitNameFocused held at 1, the kinds' names off: does the game name the target's plate? | retail | YES, both shots: name on the bar; the other plates none | q490e |
| D6 | The Names row off and on: does the name follow at once, or at the next target? | retail | at once (within 4 s), off and on | q490e |
| D7 | CineMode off: yours back? | retail | YES | q490e |
| D8 | Forever | forever | not asked: the same code, offline only | - |

Plan tree: D5 no -> the log's settings line says which value was live; then nameplateForceShowUnitName there (names
friendly plates too: the user's call). D5 yes -> done, commit.

Run 1 (q490e, 2026-12-26, retail, Windrunner Spire): 4 pass, 0 fail, errors +0, blocked +0; both shots seen. Not seen in
game: a fight with the hold on, a raid, Forever (offline only).
