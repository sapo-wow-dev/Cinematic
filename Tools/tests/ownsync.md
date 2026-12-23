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
