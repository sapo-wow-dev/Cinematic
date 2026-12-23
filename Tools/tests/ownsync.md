# Own-alpha sync: test ledger
Goal: with EllesmereUI, find which frames only the every-frame own-alpha check catches (no callback told us), so they can be hooked and the check slowed.
Code: Frames.lua (SyncAllOwnAlpha, SyncOwnAlpha counters), Core.lua (OnUpdate, ns.syncFromFrame), Support/EllesmereUI.lua, Dev/OwnSyncTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | How many every-frame runs find a change no EllesmereUI callback announced? | forever | Only 3 frames, but on EVERY run (100%, 2773 of 2773 idle, 3049 of 3049 active). Everything else: none. | qe862 |
| Q2 | Which frames are those? | forever | CompactPartyFrameMember1, 2, 5 (the game's party frames, group of 2). No EllesmereUI frame at all. | qe862 |
| Q3 | Idle vs active? | forever | Same: the same 3 frames every frame in both. Callbacks: 15 runs a minute active, none idle; they find the same 3 frames only. | qe862 |
| Q4 | What does the sync cost? | forever | Deep run: ns.SyncOwnAlphas 0.277 ms a frame of the Update tick's 0.887 (deep timing inflates it). Not deep: Update tick 0.55 of Cinematic's 0.785 ms a frame idle, grouped. | q7a6e |
| Q5 | Why do those 3 frames change every frame? | forever | Their alpha reads SECRET every pass (group raidplayers, hooked, faded by us to 0.023, secretOwn nil). TakeOwnAlpha counts a secret read as a change every pass, so ApplyAlpha (SetAlpha + FadeLooseParts) runs 3 times a frame. Members 3, 4 (plain alpha 1) never change. | q7a6e |
| Q6 | Is that every-frame loop EllesmereUI's doing, or the game's party frames with the sync on? | forever | open: the every-frame check only runs with EllesmereUI (ns.syncEveryFrame), the tick does the same without it, much less often. | q7a6e |

| Q7 | How many own-alpha frames are hooked? | forever | 85: 42 hooked, 43 not (see run 4) | q354a |
| Q8 | Does an unlisted EllesmereUI frame now flicker (micro menu, bags, minimap, objective tracker, cooldown viewers)? | forever | open: a look in game, nothing in a log shows it. `ns.perfOld.syncAll = true` restores the old walk. | q8bde |
| Q9 | What is the rest of the Update tick (0.185 ms a frame idle, the sync only 0.031)? | forever | Deep, idle, ms a frame (deep inflates ~2x): Update tick 0.329 = BuildManagedListStep 0.086 (runs 4.5 a second while idle), UpdateFrames 0.039, tick: pace 0.032, ns.Pace 0.028, ShouldBeCinematic 0.027, SyncOwnAlphas 0.027, FindMinimapHeader 0.020 (about 6 ms a call), Reachable 0.019 (9 calls a frame). Nothing above 0.09. | q49d8 |
| Q10 | Do the per-event costs (CineMode switch: quest icon refresh; a pull: combat restore) matter, in ms? | forever | A switch costs about 1.6 s of CPU over ~6 s, all of it the fade (UpdateFrames 1052 ms, SetEntryAlpha 663 ms, BuildManagedList 293 ms, SetCVar 154 ms); no quest-icon function in the top 25. A pull adds about 1.4 s over a 20 s fight, nothing named. Dylan's two event ideas: not worth it. | q49d8 |
| Q11 | Which part of the 5 s rescan (BuildManagedListStep) is the slow one in game? | forever | ScanAddonFrames 10.4 ms a round (35%), ScanTopLevelFrames 7.0 (23%), FindMinimapHeader 6.4 (21%), scanner 14 3.7 (12%); the other 20 parts under 1 ms each. A round is about 29 ms deep, one part a tick, so one tick costs up to 10 ms every 5 s. The two biggest walk every child of UIParent (about 570+) with Reachable and Name each round, once per loaded known addon. | qe33b |
| Q12 | After the gate (2026-12-23-rescan-gate.md): does the rescan's total fall, and do the walks skip (scan walk skipped: top, addon, minimap)? | forever | open | run 9 deep step, compare scan ms with run 8's 355 ms a minute |

## Plan tree
Run 6: Q9 and Q10 only. Q9 big single function -> fix that, not Dylan's list. Q9 spread thin -> stop, the tick is done. Q10 a switch or pull costs many ms -> defer or skip (Dylan's two ideas), with a card and matrix; small -> drop them. Dylan's 20-30 Hz throttle and scan cursor stay out (the sync is 0.031 ms now; the throttle risks the flicker).
Run 1 showed the every-frame check is NOT catching EllesmereUI's own frames: 65 own-alpha frames, 3 of them (the game's party frame members) changed every frame, 62 never. So the check's cost is those 3 frames (ApplyAlpha each frame?), or the loop itself.
Q5 secret alpha read each pass (the code comment says it does): then SyncOwnAlpha runs ApplyAlpha 3 times a frame for nothing when the entry is not faded. Fix: skip the write when the alpha is secret and we are not fading it. Cheap, no flicker risk, and offline testable (partyflicker.lua already has the secret tile).
Q5 a real ping-pong (the game or EllesmereUI writes it back each frame): the fix is the frame's owner, hook them instead.
Run 2 (this test with the deep step) answers Q4 and whether the fix is worth it; Q5 needs the 3 frames' alpha read (secret or number) logged: added to the next run.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 qe862 | 2026-12-23 | ownsync (idle, active) | Q1, Q2, Q3 | Q4: no deep recording, the sync inside "Update tick" not split out. Q5, Q6: not asked. |
| 2 q7a6e | 2026-12-23 | ownsync (setup, idle, deep, active) | Q4, Q5 | Q6 needs a run without EllesmereUI. Note: the "callback" label counts every caller but the every-frame check (the tick too), not only EllesmereUI's. |
| 3 qb95b | 2026-12-23 | ownsync confirm, after 786396df | The 3 party frames: found changed 284 times a minute each, not 2791 (about 5 a second, as meant). | Cost barely moved: deep ns.SyncOwnAlphas 0.231 ms a frame (was 0.277, 99 own frames now against 84, a city), Update tick not deep 0.549 (was 0.55). The cost is the loop over every own-alpha frame (a GetAlpha read each), not the 3 writes. Q7: how many of the 99 are hooked, so the backstop could be slowed for those too? |

## Reevaluation before run 4
- Broke: the plan said the cost was the 3 party frames' writes; qb95b showed those dropped 10x while the sync's cost barely moved (deep 0.277 to 0.231 ms a frame, 99 own-alpha frames).
- Unknown: how many of the own-alpha frames are hooked (the hooks follow their writes at once, so the poll could slow for them) and which are not (the sync is their only follower), by group and name. Nothing else is open that a run can answer: Q6 (without EllesmereUI) needs the addon off, a different run.
- Covers: step 1 (setup) logs hooked and not hooked by group and every not-hooked name. It runs alone (steps 1), seconds, hands off; the 60 s recordings stay proven and are left out.
| 4 q354a | 2026-12-23 | ownsync setup | Q7: 85 own-alpha frames, 42 hooked, 43 not. Not hooked: chat 17 (ChatFrame1-10 and its buttons), cooldown viewers 4, party 6 (unnamed), addon frames 11 (FishFry, HealKit, glGuide, glOngoing, ProcDoc), BagsBar, MicroMenuContainer, Minimap, ObjectiveTrackerFrame, SuperTrackedFrame, GeneralDockManager. Hooked: raidplayers 6, minimapaddons 7, chat 10, party 2, Polestar frames and others. | Which of the 43 EllesmereUI really changes without telling us: the ones in Support/EllesmereUI.lua's FollowOwnAlpha list (MicroMenuContainer, BagsBar, Minimap, ObjectiveTrackerFrame) and its cooldown viewers; the chat, FishFry, HealKit and the rest are not its frames. |
| 5 q8bde | 2026-12-23 | ownsync confirm, after 686ba90d | Idle Update tick 0.185 ms a frame (was 0.55), Cinematic 0.294 ms a frame (was 0.785); frames on the every-frame list 8 a run (was 84-99); the every-frame check found 0 changes (the callbacks found the party frames' 12 a minute); active 0.290 ms. 0 errors. | Q8 (no unlisted EllesmereUI frame flickers) is a look in game: nothing in the log can show it. |
| 6 qe3e8 | 2026-12-23 | ownsync deep events | Nothing usable. A deep recording threw `Dev/Uncovered.lua:56` x100 (a parent a tainted hook can't index, from HealForever making party frames), the safety stopped Cinematic ("an error kept repeating"), so the update tick ran 0.03 times a frame and CineMode never came back on. The deep top shows Camera script watcher 0.298 of 0.463 ms a frame, a different feature, but with the tick suspended it is not a clean read. The pull took 146 s, past the 120 s window. | Q9, Q10: the root bug is fixed (NewestChild in a pcall, offline check in Tools/offline/uncovered.lua); the events step now records a window per event (a switch window, then a pull window that opens at the ask and closes 3 s after the fight). |

## Reevaluation before run 7
- Broke: run 6 assumed deep mode was safe to leave on for 120 s; it wasn't (Uncovered.lua:56 x100 suspended Cinematic), and one 120 s window was shorter than the player's pull (146 s), so no event was measured.
- Unknown: Q9 (what is the rest of the update tick, with the tick really running) and Q10 (ms of a CineMode switch and of a pull), plus whether the Camera script watcher (0.298 ms a frame in a suspended run) really is the biggest section; Q8 stays a look in game.
- Covers: the deep step (60 s, the 25 biggest, now with the fix) answers Q9 and the watcher; the events step answers Q10 with a window per event and total ms. Both end with the errors line: any error stops the reading as unclean.
| 7 q49d8 | 2026-12-23 | ownsync deep events | Q9, Q10 (see the questions). 0 errors, every-frame check ran every frame. | Open: why BuildManagedListStep runs 4.5 times a second idle (a code read, not a run); Q8 (a look in game); Q6. |
| 8 qe33b | 2026-12-23 | ownsync deep | Q11 (see the questions). 0 errors. | Next: gate the UIParent walks (child count and managed version unchanged: skip, a full round now and then), needs an audit card. |

