# NPC voices: test ledger
Goal: find out whether Cinematic can silence NPCs (bug list B126)
Code: Camera/Camera.lua (Fishing volume), Visions/CombatSoundRules.lua, Atmosphere/Music.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does any code of ours write Dialog, turn a sound switch off or mute a file? | both | NO | code, 2026-12-28 |
| Q2 | Do NPCs speak with CineMode on, sound settings up? | forever | YES, a vendor's greeting (Questie the only other addon) | q5682 step 1 |
| Q3 | Does a talk write a sound setting, or stop or mute a sound (any addon)? | forever | NO, 0 calls, settings the same after | q5682 step 1 |
| Q4 | Does the sound of taking a quest play? | forever | open | not covered by q5682 (a vendor) |
| Q5 | What silences the player's NPCs? | unknown | open | needs their /cine log and sound settings |

## Plan tree
Q2 yes -> not made to happen here: ask for /cine log and the sound settings. Q2 no -> step 2 (CineMode off) in the same
run: heard there = ours, and Q3's calls name it; silent there too = not CineMode, look at the calls.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q5682) | 2026-12-28 | /cine debug npcvoice | Q2, Q3 (2 pass, 1 skip, no errors) | Q4: the talk was a vendor's. Q5: the player's client, version and addons aren't known |
