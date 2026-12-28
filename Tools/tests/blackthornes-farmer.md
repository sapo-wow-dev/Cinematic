# Blackthornes Farmer's nameplates: test ledger
Goal: a living mob's health bar and level come back after both addons hid them (a player's report, Forever, 2026-12-28: names with no bar, /reload fixes it).
Code: Support/BlackthornesFarmer.lua, Plates/PlateParts.lua (platePartsKept.own); Dev/BlackthornesFarmerSupportTest.lua (the ready recipe and `/cine debug farmersupport`); offline: Tools/offline/farmerplates.lua (every order of the two, and the test rehearsed). Forever only.
Notes on the addon: Tools/addon-kit/addons/Blackthornes_Farmer.md

## Questions
| # | Question | Client | Answer |
|---|----------|--------|--------|
| Q1 | Does the clash happen in game: the bar at 0 with neither addon hiding it? | forever | offline yes (both addons' real code, 2026-12-28); in game yes: a body's bar stayed at 0 with us not holding it, 1.5 s after the interact key's pick was turned off (qd876). Farmer's own release isn't readable, so that it had let go is from its code |
| Q2 | Fix off: does a living mob's bar stay gone? Fix on: does it come back? | forever | yes: off 9 of 9 still gone after 2.5 s, on 0 of 9 gone, 19 parts put back (qd876, shots looked at). The test set those bars to 0 itself |
| Q3 | Does a body's bar stay hidden by Farmer with the fix on? | forever | yes, 0 of 15 looks (qd876) |

## Plan tree
- Q1 no: the clash step's lines say who held the bar and what alpha each step left.
- Q2 no with the fix on: held by us (the line says) or the unit not read as a living enemy.
- Q3 no: the body reads as alive or as not the interact key's pick.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qd876 | 2026-12-28 | farmersupport | Q1 Q2 Q3, 9 pass 0 fail, 0 errors | the clash arising by itself in a dungeon (the player's case) wasn't played |
