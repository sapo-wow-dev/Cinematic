# Name and plate settings written in a fight: test ledger
Goal: the Options search box (or Nameplates page) opened in a fight gives no blocked lines
Code: Core.lua (FightStops, Sync/Park/Unpark), Dev/CVarTraceTest.lua step fightwrites

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Which nameplateShow* / UnitName* settings are blocked when changed in a fight? | retail | every UnitName* (16 a write); nameplateShow* only the secure-flagged | run 1, rule retail.cvar.unitname-fight-blocked |
| Q2 | Does the game's secure flag name them all? | retail | NO: false on every UnitName* | run 1 |
| Q3 | Does the blocked write still take, and what else moves with it (minions -> pets, guardians, totems)? | retail | a UnitName* write takes, a flagged plate one does not; Minions moves its pets, guardians, totems, with no block of its own | run 1 |
| Q4 | Is a same-value write blocked too? | retail | yes, the same number | run 1 |
| Q5 | UnitName* in a fight on Forever? | forever | not tried; left as it was | |

## Plan tree
Q1 some -> FightStops says yes for those on Retail, they wait for the fight's end; a click on one meanwhile must stay yours.
Q1 none (Cinematic paused) -> the blocks come from what runs on the change, ours or an addon's: the order of events in each line says after which setting.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-29 | cvartrace fightwrites (retail, q18e4) | Q1 to Q4 | none; the fix (ns.CVarFightWaits) is proven offline only: panelresetmatrix.lua retail, 41 writes before, 0 after |
