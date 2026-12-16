# Addon clash finder (Conflicts.lua, Frames.lua ReapplyIfChanged)

Kit test: /cine debug addonclash (Dev/AddonClashTest.lua). Offline: Tools/offline/addonclash.lua (ALL PASS 2026-12-10).

## Open questions
- Q1: does a stand-in addon setting a faded game frame's alpha get counted by the real put-back paths (watch, pass) and named from the hook's stack in game?
- Q2: is a hooksecurefunc on that game frame's SetAlpha clean (no dev errors / BLOCKED) on Forever?
- Q3: Theirs: the frame let go with no flips; the chat line shown once
- Q4: Ours: faded again with the stand-in still at it, no flash (hooked follow on a game frame)
- Q5: forgotten: CineMode fades it as before

## Runs
- q3b44 (Forever, 10/2): Q1 yes (PlayerFrame, named in 2.5 s, 3 flips before); Q2 clean (0 errors, 0 blocked, hook on PlayerFrame:SetAlpha); Q4 yes (0 flips, top 0.00); Q5 yes. Q3 FAIL: yielded but still faded/flipping 1-4 s later: the frames pass wasn't woken (timer up to 5 s). Fix: ApplyClash sets ns.framesWake + WakeTick. Offline now pins the wake (it called SyncSwitches by hand, which hid it).
- q203b (Forever, step 1, 8/0): Q3 yes: let go within 1 s, 0 flips in 3 s after (8 flips before). Shots reviewed: Theirs shows PlayerFrame up (q203b 192324), Ours faded (q3b44 191803). All questions closed.
- Q6 (user asked 2026-12-10, "what is the performance"): in 90 s of usual play with CineMode on, how many put-backs get counted (and on which frames), the counting's us each, how many frames get flagged and hooked, the stacks' ms, idle hook calls. Step 4 (cost), counters ns.clashStats (dev only).
- qb246 (Forever, step 4, Stormwind, no fight, Controller Forever loaded): 4 put-backs in 90 s (0.04/s, all "party"), counting 0.164 us each (~0 ms/s), 0 frames flagged/hooked, 0 stacks, 0 idle hook calls, no clash found. Q6 answered for town play; NOT covered: a fight (cast bars fading each frame), the one place counts could climb.
- Q7 (user asked 2026-12-10 "Yes, with a fight"): the same cost over one short fight, where cast bars fade each frame: step 5 costfight.

## Reevaluation before run 4
- Broke: q3b44's Theirs step: the yield waited for the frames pass timer; the offline check called SyncSwitches by hand and hid it (fixed, wake pinned offline, q203b passed). Runs 3 and 4 are new questions the user asked (cost), not fixes.
- Unknown: Q7 how many put-backs a fight brings and on which frames (cast bars? target frame?); does any game frame reach the count in a fight and get hooked; what its 12 stack reads cost in ms in game; how often a leftover hook is called afterwards; does a real addon (Controller Forever) get flagged in a fight. Not this feature's run: retail in game, Show/Hide fights (not built).
- Covers: step 5 (costfight) answers every Q7 item above in one short fight, from the log's cost lines; retail and Show/Hide stay out (no retail client run asked; Show/Hide not built).
- q7d46 (Forever, step 5, Elwynn, solo, fight 3 s): 28 put-backs in 8 s (3.69/s), ALL on "party" entries (no names: the finder never flags unnamed frames); counting 0.163 us each = 0.0006 ms/s; 0 flagged/hooked, 0 stacks, 0 idle hook calls, no clash found. Cast bars: 0 put-backs. Q7 answered for a short fight. Open (not this feature): why the party entries get their alpha changed ~4/s in a fight while solo.
- Q8 (user asked 2026-12-10 "Queue it"): who sets CineMode's party entries' alpha ~4/s in a fight while solo (q7d46): ControllerForever, the game, or us? Steps 6 (with ControllerForever) and 8 (Cinematic alone, solo none), a dev hook on each party entry's SetAlpha naming the caller's folder with a sample stack. If ControllerForever: the finder misses it (unnamed frames).
- qf475 (Forever, steps 6-9): Q8 answered: NOT ControllerForever. Same with it (fight 19 s: game 36, Cinematic 36) and alone (fight 14 s: game 28, Cinematic 28), 1.5/s each. The game's PartyMemberFrame.lua:628 UpdateNotPresentIcon -> self:SetAlpha(1), from its OnEvent (:712, UNIT_FLAGS / PARTY_MEMBER_* / UNIT_CTR_OPTIONS: UNIT_FLAGS for ANY unit, so a fight fires it while solo); our party script hook (Frames.lua ~18018, onPartyScript -> ReapplyIfChanged) puts the fade back in the same event, before the frame is drawn: by design, no flash expected. Solo set and put back; 0 errors.

## Run after the 2026-12-15 fix
- Found by q56a1 (Who changes it log): the game writes stack lines as "[Interface/AddOns/X/File.lua]:N", the audit's reading (c0a46289, v2.1.51) kept the "]" on the file name, so our own hook lines never matched HOOK_FILES and no addon was named in game (bug B67). Offline checks used unbracketed stacks and passed. Fixed in Conflicts.lua OwnerOf; addonclash.lua and clashownermatrix.lua now use the game's form (the old code fails them). Q1 (named in game) is open again until the queued run of steps 1-3.
- q0df4 (Forever, steps 1-3, 2/7/1): test bug, not the fix: it fought over PlayerFrame, whose alpha reads secret (health curve), so no put-backs were counted. The test now skips curveDrawn and secret-alpha frames.
- q1bbd (Forever, steps 1-3, 12/0): the finder named CinematicStandInAddon on MinimapCluster in 5.5 s from the game's real stack form (13 flips before), Theirs 0 flips, Ours 0 flips, forgotten fades as before. B67 fixed (uncommitted).
