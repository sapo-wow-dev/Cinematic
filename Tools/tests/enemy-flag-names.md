# Enemy names, PvP flagged or not: test ledger
Q1-Q6 CLOSED 2026-12-27, that build undone (Q7: the Cinematic theme's soft yellow, the user the same day, "Make the fix"): the blue name is the game's own, and yellow is right for a flagged enemy while you aren't flagged (you can attack
them, they can't attack you: Blizzard_GameTooltip GameTooltip_UnitColor; our names take the game's color). Pinned by Tools/offline/enemynamecolor.lua.
The goal was: an enemy player's name red while flagged and yellow while not. Bug B224.
Code: Plates/PlateParts.lua (TintUnit, PaintName), as before the build. The kit test enemyname went with the build.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A real unflagged enemy: the game's reads? | forever | canAttack false, friend false, pvp false, reaction 2, selection type 4 (extended 5): ns.NameFoe says "unflagged", right | run 2 |
| Q2 | Our name on them yellow? | forever | Nothing of ours to color: 2 of 2 targets had no nameplate | runs 2, 3 |
| Q3 | The game's own name color for them? | forever | Blue while alive (0,0,1; run 2), yellow as a ghost (1,1,0; run 3): one target each | runs 2, 3 |
| Q4 | Which game setting gives an unflagged enemy a nameplate? | forever | Neither, for this one: no nameplate near by at enemies'/friendly players' 1/1, 1/0, 0/1, 0/0 | run 2 |
| Q5 | Do unflagged enemies get a nameplate, or flagged ones alone? | forever | Flagged alone, as far as seen: 2 of 2 flagged had one, 0 of 2 unflagged. Retail not looked at | runs 2, 3 |
| Q7 | A flagged enemy while you aren't: does UnitCanAttack(them, you) say false, and is our name soft yellow on the Cinematic theme (ns.NameFoeColor)? | forever | open: the user was flagged throughout, "this is harder to test". Offline only (enemynamecolor.lua) | - |
| Q6 | Does Enemy players on Never take the game's blue name away? | forever | NO, our bug: UnitNameEnemyPlayerName stayed 1 and the name stayed up (shot 124434). ns.plates.NamesOnPlates (Effects.lua) leaves the game's names on while that kind's nameplates are up; an unflagged enemy never gets a nameplate. Fixed the same day (Effects.lua ns.UpdateCVars, nevernamesmatrix.lua): seen in game, setting 1 -> 0 and no name on the target (shot 130031) | runs 4, 5 |

## Known offline
enemynamecolor.lua (the game's red and yellow kept).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q9cee) | 2026-12-27 | enemyname | none | All: in The Barrens it counted 0 enemy players with a plate for 30 s and the user skipped ("test isnt working"). It knew an enemy by ns.NameFoe (the read under test), looked at plates only and never logged how many plates there were or the plate settings, so the log can't tell "nobody there" from "the game gives them no plate". Run 2: you target them, told by faction, every count and setting logged, each setting tried. |
| 2 (qbce8) | 2026-12-27 | enemyname | Q1, Q3, Q4 | Q2: no nameplate on the target. The blue name is the GAME's, which no addon can recolor: B224's cause was wrong for the player's case. Run 3 looks at every nameplate of the other faction and tries the two name settings. |
| 3 (q39b0) | 2026-12-27 | enemyname | Q2, Q5, most of Q6 | The user was a ghost and running, so the target left the frame for the two shots with enemy players' names at 0. Rule forever.plate.unflagged-enemy-none. The user (2026-12-27): take it out. |
| 4 (q7b76) | 2026-12-27 | enemyyellow | Q6: NO, a bug of ours | Q7 skipped: it needs you unflagged with a flagged enemy near. Don't requeue it alone. |
| 5 (q4f75) | 2026-12-27 | enemyyellow never | Q6: fixed, 2 pass | Q7 only (offline). |

## Reevaluation before run 4
- Broke: we took the blue name for ours. Runs 1-3 built on that; the game draws it, on players with no nameplate. Yellow was also read as "unflagged": it is "flagged while you aren't".
- Unknown: Q7 does the game say a flagged enemy can't attack you while you're unflagged, and is our name soft yellow then? Q6 does Enemy players on Never take the blue name away (the target was out of frame in run 3)? Do names on screen change as your own flag turns?
- Covers: step yellow answers Q7, step never Q6 (setting read and two shots, taken only while you stand still). Your own flag turning live is not covered: it needs 5 minutes unflagging; offline only (enemynamecolor.lua fires UNIT_FACTION).
