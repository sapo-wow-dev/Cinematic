# NPC titles with the game's NPC Names on None: test ledger
Goal: a player gets NPC titles alone in a city, and the name of the one they target (support, 2026-12-31).
Code: Plates/FollowGame.lua (HoldsName, TargetNameHeld), Effects.lua (PlateAlphasOnce), Plates/PlateGuild.lua, Plates/PlateSleep.lua
Report: NPC Names None, Friendly NPC Nameplates off, Cinematic reset, client and version not given ("updated today").

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Why no titles while walking? | both | SEEN on Forever (names held true): Respect Blizzard setting (NPC names) holds the Service NPCs row back | follow.NAMES.ServiceNPCs, qf52a |
| Q2 | Why no name on the target? | both | SEEN on Forever (name level 0.00): its kind shows "none" (plates off, names off) | follow.TargetNameHeld, qf52a |
| Q3 | Who draws the gold title on mouseover: our line, another frame, or the game? | forever | NOT SEEN here: no title by the mouse, in no frame and in no shot. Still open for the player | qf52a |
| Q4 | Does it stay after the mouse leaves? | forever | not seen here (Q3) | qf52a |
| Q5 | Respect off for NPC names: titles alone, and the target's own name? | forever | YES: target's name 1.00 with its title; 2 others the title alone | qf52a |
| Q6 | What does unticking Respect write? | both | by code: UnitNameInteractiveNPC on, as yours (SyncNameRow): out of CineMode the game shows those names. Not run | Effects.lua |
| Q7 | The same on retail | retail | open: not run | |

## Plan tree
Q3 our line -> a bug: the log's levels say which row lifts it; fix it. Q3 no frame has it, the shot shows it -> the game's; the reply says so.
Q3 nothing anywhere -> not seen here yet: ask for /cine log. Q5 yes -> the reply is that one box. Q5 no -> the target's row or the kinds: the log's kept= line.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qf52a) | 2026-12-31 | npctitle 14 | Q1, Q2, Q5; 3 pass, 0 errors, 5 shots read | Q3, Q4: the gold title never came here. His client, version, addons and changed settings are unknown: his /cine log and /cine why |
