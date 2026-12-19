# Selected plate grows: test ledger
Goal: find why an enemy nameplate (bar, level box, name) is bigger when targeted (the user, 2026-12-17, two shots).
Code: Dev/NameScaleTest.lua (nameSizeTest step "selectedplate"), Plates/PlateParts.lua plateNameCounter (names only, Forever)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game's nameplateSelectedScale grow the whole target plate, bar and level box included? | forever | YES: at 1.5 vs 1 every part is 1.5x (bar frames 311.3 -> 207.5 px, level box 52.5 -> 35.0), rule forever.plate.selected-scale-whole-plate | run 1 qbdb4 |
| Q2 | At nameplateSelectedScale 1 is the targeted plate the untargeted size? | forever | OPEN: C read 1.000 x UI, but B (untargeted) was never measured (ClearTarget BLOCKED); the 12-01 rule says untargeted is 1.0 x UI | run 1 |
| Q3 | Is FlareUI's Nameplates module up in the user's shots? | forever | NO in this run (only CinematicDev loaded); the user's own shots: not known | run 1 context |
| Q5 | Who set nameplateSelectedScale to 1.500 (game default 1.2)? | forever | open: no Cinematic code writes it (grep); the run found it at 1.500 before it started | run 1 |
| Q6 | Can a test untarget/retarget? | forever | NO: ClearTarget and TargetUnit are ADDON_ACTION_FORBIDDEN even in a click | rule forever.target.cleartarget-targetunit-forbidden |
| Q4 | Does today's code (12-17) touch it? | forever | NO: no code writes the setting, plateNameCounter untouched (audit, git log since 12-17) | audit |

## Plan tree
Q2 yes (growth is the setting): fix = hold nameplateSelectedScale at 1 in CineMode (a CVar the player owns: needs the user's OK, cvars-owned.txt, migration note) or counter the plate's own scale for every part. Q2 no: the parts list names what else grows; look there.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-17 | namesize selectedplate (qbdb4; 3 adds refused first: step number, then protected calls twice) | Q1, Q3, Q6 | Q2's B read: ClearTarget blocked, so A = B. Fixed: the player untargets and retargets, the step waits on UnitExists / UnitGUID |
