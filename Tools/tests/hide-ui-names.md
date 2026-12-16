# Hide the UI: pet names: test ledger
Goal: the Hide the UI key leaves no pet names on screen.
Code: UI/HideUI.lua (ns.ToggleUI), Effects.lua (names and plates), Dev/PetPlateTest.lua (`petname hidden`)

Report (the user, 2026-12-14): the Hide the UI key doesn't hide pet names.
Known from code and log: the key only calls the game's SetUIVisibility, as
Alt+Z does, and changes no name setting. The friendly pet name settings were
already 0 at that day's login (yours) and 0 in CineMode.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Who draws the name left up: a nameplate (the game's text or ours), or the game over the head? | forever | PARTLY, run 1 (q6ee0): hidden by our key, 0 plates (C_NamePlate empty); with CineMode OFF the names of players, NPCs and the pet stayed up (shots 5-7), so the game draws them over heads. With CineMode ON none showed, but the pet was not targeted (CineMode shows a pet's name only then): the 2026-12-14 report is not reproduced nor ruled out | run 1, 3 |
| Q2 | Does SetInWorldUIVisibility(false) hide it? | forever | NO, run 2 (qeafd) 5b: with CineMode off and the UI hidden, SetInWorldUIVisibility(false) left every name up. Its (true) also put the plates back over the hidden UI (18 plates, bars and names), so it is not used again | run 2 |
| Q3 | Do the pet plate settings off hide it? | forever | NO: with CineMode on, plates were already 0 once the UI was hidden, so a plate is not what stays | run 1 |
| Q4 | Do the pet name settings decide it with the UI hidden (CineMode off)? | forever | YES for the pet: Bear's name up with the settings as the player's (shot 5) and with pet names on (6), gone with them off (7). Players' and NPCs' names too (run 3, q837c, shot 5c): every UnitName* setting held at 0 with the UI hidden and CineMode off, no name left anywhere; plates stayed at 0; set back, the names came back (6), pet names off took only the pets' (7) | run 3 |

## Result (2026-12-16)
Only CineMode OFF leaves names up over a hidden UI: the game's own head names, set by the UnitName* settings. Not plates, not the in-world call. Fix: hold those settings at 0 while hidden (ns.CVarSet held set), put back when the UI shows, by any route.

## Plan tree
Q2 yes -> call it with the key (one call per press). Q2 no, Q3 yes -> hold pet
plates off while hidden. Only Q4 yes -> hold the pet name settings off while
hidden. A text of ours up on a hidden plate -> fix where it's drawn.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| - | not run: taken off the queue 2026-12-14, the user "for now" | petname hidden | | Q1-Q4 |
| 1 | 2026-12-16 | petname hidden (queue q6ee0), queued again on the user's OK after a player's 2nd ask (Discord "Hide ui") | Q3, Q4 (pet); Q1 partly | Q2 (nothing to hide with CineMode on), players/NPCs, CineMode on with the pet targeted (the step asked for it untargeted) |
| 2 | 2026-12-16 | petname hidden again (qeafd): 5b in-world off with CineMode off; 5c every name setting off | Q2 (no) | The pet was never targeted (shot 1: a player, Taquilla Dance, was); 5c-7 tainted by 5b's InWorld(true) putting plates back. Q4 players/NPCs, CineMode on with a pet targeted |
| 3 | 2026-12-16 | petname hidden again (q837c): 5b dropped; the step waits until a pet is really targeted; 5c every name setting off | Q4 players/NPCs/pets: YES. Q1 CineMode on with a pet targeted: no name showed up or hidden (shots 1-4), the 2026-12-14 report not reproduced | the CineMode-on pet report, if it still happens: needs the exact spot (name over a pet with the UI hidden and CineMode on) |

| 4 | 2026-12-16 | petname hidden (qd4c2), the fix built | the built fix, Forever: every name setting held at 0 over the key-hidden UI with CineMode off (shot 5: no name on screen, as against shots of runs 1-3), yours back with the UI, the set let go; 6 pass 0 fail, 0 errors | the CineMode-on pet report (not reproduced); retail untested |

## Reevaluation before run 4
- Broke: run 2 changed two things at once (the in-world call and its `true` put plates back over the hidden UI, tainting the shots after it) and the pet was never targeted (a player was, the step had no check). Run 3 fixed both and answered Q4; the fix is now built.
- Unknown: does the built fix (HideUI.lua NAMES_OFF) hold every name setting at 0 over the key-hidden UI with CineMode off, and put yours back as the UI shows, on Forever? Does the 2026-12-14 CineMode-on pet report still happen? (not reproduced in runs 1-3). Retail: not tested, the settings and call are the same.
- Covers: run 4 answers the first (new verdicts in step hidden: held at 0, set on, yours back, set let go; shots 1-5 reviewed). It cannot answer the CineMode-on pet report: no run showed a name there, it needs the exact spot from the user; the offline test hideuinames.lua covers the routes (the game's key, a fight, /cine panic, settings kept on the Game Settings page, a missing setting).
