# The game's own name for units whose plate we don't show: test ledger
Goal: take the plate away from one unit only, so the game draws its own name over its head, in place of the name we draw.
Code: Effects.lua (PlateAlphas, GameNameShown), Plates/PlateParts.lua (DrawName), Plates/PlateSleep.lua; test Dev/NpcTitleTest.lua step "one plate"

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A call or setting that gives or takes ONE unit's plate? | forever | NO: C_NamePlate and C_NamePlateManager have none, the CVars are per kind of unit | API docs, rule on the 40 plate cap |
| Q2 | Does a plate on a unit take the game's name away? | forever | YES, title too | rule forever.plate.npc-title-dropped |
| Q3 | Does hiding that plate's own frame (plate:Hide()) bring the game's name back, only there? | forever | NO: nothing over its head | q6c6a shot 121535 |
| Q4 | Does hiding only its unit frame (what PlateSleep does)? | forever | NO | q6c6a shot 121531 |
| Q5 | Does the game leave the plate hidden, or show it again? | forever | leaves it hidden (0 of 302 frames) | q6c6a |
| Q6 | With it hidden, can the unit and its plate still be read (other features need them)? | forever | YES | q6c6a |
| Q7 | Is the plate protected (Hide refused in fights)? | forever | protected: yes; Hide in a fight not tried, no longer matters | q6c6a |

## Plan tree
Q3 no (nor on a hidden frame) -> can't be done; a rule, and our drawn name stays.
Q3 or Q4 yes -> possible. Then needed: the name settings on in CineMode for kinds we'd show, and the flicker as plates come and go; Q6 and Q7 say whether the other features and fights allow it.

## Outcome (2026-12-14)
Can't be done on Forever: our drawn name stays. Rule forever.plate.hidden-keeps-head-name-away.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| - | 2026-12-14 (q2ea4) | npctitle place 11 | nothing: never left step 1 | the test's fault: a vendor was near from the start, and the kit waits for a check already true to go false first. Now it asks only when none is near (pinned in kitbatch7.lua) |
| 1 | 2026-12-14 (q6c6a) | npctitle place 11 | Q3-Q7: can't be done | nothing open |
