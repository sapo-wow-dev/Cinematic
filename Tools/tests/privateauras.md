# Blizzard_PrivateAurasUI errors: test ledger
Goal: whose are the errors `Blizzard_PrivateAurasUI.lua:408/617/636/667` ("debuffs" / "containerSettings" nil)? Known error: privateaurasui-container-not-initialized (Tools/errors/known.lua, open).
Code: Dev/PrivateAurasTest.lua (`/cine debug privateauras`), offline replay Tools/offline/privateauras.lua
Client: Forever, Dev build, gamepad UI off, in a party, out of a fight when a Reload is asked

## What we knew first
- The game's own error reports (Forever/Errors/2026-12-16_10.19.51, 10.20.20, 10.21.25_Error_29988.txt): at load, PrivateAuraInit.lua:29 adds an existing container anchor whose parent is nil; OnAnchorAdded stops at Init:304 (rawget nil), the anchor stays half made in the watcher, every later Update/ParseAllAuras errors. No Cinematic frame in any stack.
- Only CinematicDev is loaded here (no other addon).

## Questions
| # | Question | Answer | From |
|---|----------|--------|------|
| Q1 | Does another addon cause it? | no other addon is loaded here; with "every other addon off" 0 errors, same as as-is | run qb008 |
| Q2 | Does one of Cinematic's parts (Visions, Cameras, Style, Atmosphere, QoL) cause it? | open: the three watches after Reload-button reloads had 0 errors in all states, so nothing to compare | qb008 |
| Q3 | Do Frames.lua's raid aura CVar switches (raidFramesDisplayBuffs/Debuffs 1 -> 0 and back at each fight's start/end in a group) cause it? | open: one paste's errors (10:32:49) line up with a switch, the 10:49:20 ones do not, and 4 qb008 sessions switched with 0 errors | run 4 |

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| 1 | 2026-12-16 | q2e1c `secretprobe 1 3` (not this test; the errors were in its queue errors) | the errors exist | everything |
| 2 | 2026-12-16 | qcf91 `privateauras` | nothing (cut off at the first reload: begun in a fight, no Reload button) | all |
| 3 | 2026-12-16 | qb008 `privateauras` | Q1 (nothing else loaded); 3 watches after button reloads 0, 0, 0; errors DID come in the first session after a typed /reload (408 x2, 617 x1) | Q2, Q3, what differs in that first session |
| 4 | 2026-12-16 | qa16d `privateauras 8 9 10 11` | NOTHING: void. 0 errors in both fight passes (switching on / held off, 45 sets held), but the log reads `group 0` in every step: not in a group, Frames.lua switches only in a group, so no switch happened in the 'on' pass either. Test bug: steps 8-11 did not require a group (step 1 did, not run) | Q2, Q3 |
| 5 | 2026-12-16 | q924f `privateauras 8 9 10 11` | NOTHING: wasted. Steps 8-11 asked for a party (my fix for run 4) and the user plays alone in the dungeon (group 0), so all three steps were skipped; the answer lines also showed run 4's old numbers | Q2, Q3 |

## Reevaluation before run 4
- Broke: the plan was one 30 s watch after each Reload-button reload, three states; the errors did not come in any of them, only in the session after a typed /reload and at later moments (10:32:49, 10:49:20), so the watches looked at the wrong moment and the state (as is / alone / parts off) never had an error to remove.
- Unknown: do Frames.lua's raid aura CVar switches (a fight's start and end) cause the errors (Q3)? does a part of ours (Q2)? what is different in the first session after a typed /reload (a fight at login, a group change, the macro)? why did the parentless container anchor appear from 10:19 today (a game patch, Wow.exe is newer than the source export)?
- Covers: run 4 answers Q3 only: a fight through with the switching on (steps 8) and the same fight through with the two switch sets held off (steps 9 and 10), counting the errors of each pass. It does not answer Q2, the typed-reload difference or the patch question, because the first needs the errors to come first (they came in none of run 3's watches) and the other two cannot be set up by a kit step.
- Run 6 (user, 2026-12-16: "i was getting the error alone in a dungeon, i dont need a group"): no group asked; each fight pass logs how often the raid aura sets took hold (alone: 0). Errors with 0 takes = the switching is NOT the cause. Fight numbers cleared at step 8.
