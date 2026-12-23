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
| Q1 | Does another addon cause it? | open (was "no", OK'd to reopen by the user 2026-12-23): those runs reloaded only with the kit's Reload button after the kit had turned CineMode off and set its own state, so 0 errors there could not show an addon's part | runs qb008, q021e |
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

## Plan tree (run 7, lab1 to lab8, 2026-12-23)
The user: every typed /reload in a party errors; no fight needed (Q3 retired). The kit's Reload is the macro `/reload` (Dev/TestKit.lua:944), the same command, so the difference is the state of the session being LEFT (the kit turns CineMode off and keeps its own state), not the method. CineMode at login is the same in both (it comes back on by itself after a reload), so it is not a login difference. Seven arms, one Reload click each, 12 s watch at the next login: CineMode ON, OFF, ON with the raid aura switching held, ON without Visions+Cameras, ON without Style+Atmosphere+QoL, OFF again, ON again. Per login the log has the state it left with, party frames shown, raid aura CVars, anchors added/removed (the probe's hooks on C_UnitAuras.AddPrivateAuraAnchor/Remove).
- ON errors, OFF clean, hold clean: Frames.lua's switching. Fix card follows.
- ON errors, OFF clean, hold errors, one parts arm clean: that part group; next run bisects it.
- both parts arms error: CineMode's own state; bisect.
- OFF errors too: not the state left; setup (the kit's) is not the difference, the run did not explain it.
- nothing errors: not reproduced; a typed /reload with CinematicDev off at the character screen, read the game's own console log.
Facts found on the way: C_UnitAurasPrivate is nil for addon code (the anchors the game holds cannot be listed); the game's own party frames add the container anchors (parent CompactPartyFrameMember1-5), several times per unit per login, with a real parent at the add.

## Reevaluation before run 4
- Broke: the plan was one 30 s watch after each Reload-button reload, three states; the errors did not come in any of them, only in the session after a typed /reload and at later moments (10:32:49, 10:49:20), so the watches looked at the wrong moment and the state (as is / alone / parts off) never had an error to remove.
- Unknown: do Frames.lua's raid aura CVar switches (a fight's start and end) cause the errors (Q3)? does a part of ours (Q2)? what is different in the first session after a typed /reload (a fight at login, a group change, the macro)? why did the parentless container anchor appear from 10:19 today (a game patch, Wow.exe is newer than the source export)?
- Covers: run 4 answers Q3 only: a fight through with the switching on (steps 8) and the same fight through with the two switch sets held off (steps 9 and 10), counting the errors of each pass. It does not answer Q2, the typed-reload difference or the patch question, because the first needs the errors to come first (they came in none of run 3's watches) and the other two cannot be set up by a kit step.
- Run 6 (user, 2026-12-16: "i was getting the error alone in a dungeon, i dont need a group"): no group asked; each fight pass logs how often the raid aura sets took hold (alone: 0). Errors with 0 takes = the switching is NOT the cause. Fight numbers cleared at step 8.
| 6 | 2026-12-23 | q021e `privateauras` (all 11 steps ran from the box by hand, not the queue) | Same pattern as run 3: 2 errors (408) at 07:27:29, in the session that began at the typed /reload before the run (the same session as the user's paste, x3 at 07:26:08), none in the 30 s watches after the three button reloads: as is (with FreeGridBars) 0, Cinematic alone 0, parts left out 0. Parts or another addon are not what differs: the later 'as is' session had the same addons and parts, 0 errors | Q3 (step fighton: "Can't do it", in Ironforge with no mob; the hold steps never ran), Q2 (nothing to compare: errors come only in the first session after a typed /reload), why that first session |
| 7 | 2026-12-23 | qdd2a `privateauras lab1..lab8` | The state left decides it. ON arms 5, 5, 5, 3 errors (408) at the next login, OFF arms 0, 0, ON with the raid aura switching held 0. Without Visions+Cameras 5, without Style+Atmosphere+QoL 5: not a part. What differed at the Reload: raidFramesDisplayBuffs 0 in every ON arm, 1 in OFF and in the held arm (held also blocks the next login's switching). Frames.lua's raid aura sets (AURA_CVAR_ROWS, Forever's forbidden raid frame auras) are in it | whether it is the setting at 0 at the Reload, CineMode's other state, or the switching at the next login (run 8, cv1..cv5) |
| 8 | 2026-12-23 | qddf7 `privateauras cv1..cv5` | The setting at the Reload is it, CineMode or not: ON as it comes 3, 3 errors; ON with the raid aura sets let go before the Reload 0; OFF with the sets forced on (setting 0, CineMode off) 3. At every login our PLAYER_LOGIN line reads raidFramesDisplayBuffs 1 (the logout let-go wrote it back) and the +1 s line 0/0, so it is not a persisted 0 at load; the likely cause (NOT proven: no arm skipped it) is the let-go AT the logout: ns.LetGoForLogout (Core.lua:5972) turns the two secure sets off in PLAYER_LOGOUT, which has the game rebuild its raid frames (Frames.lua says each switch does) in the middle of the teardown | which fix holds (run 9) |

## Reevaluation before run 4
- Broke: the plan assumed the kit's Reload differed from a typed one; it does not (same macro). The variable was the session left, then the raid aura setting at the Reload (runs 7, 8).
- Unknown: whether skipping the let-go of the two aura sets at the logout (leaving 0 saved, the player's own value back at the next login from ns.db.savedCVars) stops the errors, or the game's own load with the saved 0 errors too; whether a typed /reload in a group with the real fix is clean; whether logout and Exit Game are the same.
- Covers: the fix run (arms: the same ON as it comes, with and without the fix; a typed /reload by the user) answers the first two; the third is outside this bug.
| 9 | 2026-12-23 | q32cc `privateauras cv1..cv5` with the C_UI.Reload fix | Errors 0 in all four arms (before the fix 3, 3, 3 in arms 1, 3, 4). But raidFramesDisplayBuffs reads 0 at every next login (+12 s too, CineMode off), where it read 1 before the fix: the let-go at the reload call did NOT write the 1 back, and it cleared the set, so PLAYER_LOGOUT had nothing left to write: the player's Buffs setting is left at 0. A regression in the fix, not yet explained (the write ignored in the hook, or deferred) | why the write didn't stick (the fix now logs before/after, run 10: cv1 cv2) |
| 10 | 2026-12-23 | q65cf `privateauras cv1 cv2` | The hook logged "back to 0" then "Buffs 0 -> 0": the value SAVED for the player was already 0 (poisoned by the earlier stuck state), so the let-go wrote 0. Run 9 cannot say if the fix writes 1: the start was already 0. Not an answer; the test now resets both settings to 1 and clears the saved value before arm 1 (log line "cv start"). | Whether the hook writes the real 1 back from a clean start; why the first stuck 0 came about. |
| 11 | 2026-12-23 | qf423 `privateauras cv1..cv5`, the setting reset to 1 first | The fix holds from a clean start: 0 errors in all four arms, the hook's let-go `0 -> 1`, Buffs 1 at every next login. | A typed /reload by the player; the stuck 0's first cause. |
| 12 | 2026-12-23 | qd963 `privateauras cv1..cv5`, in The Hall of Thanes (a 5-player dungeon, group of 2) | Same result in an instance: 0 errors in all four arms, Buffs 1 at every login. Not a raid or battleground, and no reload in a fight. | Raid and battleground (10 to 40 frames); a reload in a fight (the hook returns early in combat, the old logout path runs). |

## Reevaluation before run 7
- Broke: run 10's start was a Buffs setting already saved as 0 (the hook logged "back to 0"), so it could not show whether the C_UI.Reload let-go writes the real 1 back. The 0 was left by an earlier exit of the fix or the lab arms, and the addon then took it as the player's own value.
- Unknown: (1) from a clean start (both settings 1, nothing saved), does the hook write 1 back and does the next login read 1; (2) are the errors still 0 then; (3) how the first stuck 0 came about (the hook's let-go, or the logout path).
- Covers: the cv steps now log "cv start" (the state found) and reset to 1, then the four arms log each login's Buffs/Debuffs and errors: (1) and (2) by arms 1 to 4; (3) by the "cv start, reset" lines and arm 1's hook line (before/after). A typed /reload by the user afterwards is outside the kit.
