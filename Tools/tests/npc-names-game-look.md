# NPC names the game's way: test ledger
Goal: tell a player how to get the game's own names over NPCs back (support, 2026-12-20, B-list: a setting question).
Code: Effects.lua (ns.PlatesForcedHere, ns.NamesAlone, FORCED_PLATE_CVARS)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does an NPC with a plate get a name over its head? | forever | NO, the plate's name only (white, outlined) | rules forever.plate.npc-title-dropped, npc-name-white |
| Q2 | Friendly NPC plates off: name and title over the head again? | forever | YES | forever.plate.npc-title-dropped |
| Q3 | CineMode on, both pages off: your own plate setting back? | forever | open | run 1 |
| Q4 | Then, with the game's plates off, the game's names over heads while CineMode is on? | forever | open | run 1 |

## Plan tree
Q3 yes, Q4 yes -> the reply: both pages off, and the game's friendly NPC nameplates off. Q3 no -> a give-back bug: fix it, the log's holder line says who keeps it. Q4 no -> something of ours still holds plates: CVarHolder in the log.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
