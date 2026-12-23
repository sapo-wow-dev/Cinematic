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

## Plan tree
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
