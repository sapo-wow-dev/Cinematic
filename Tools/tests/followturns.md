# Follow Turns: test ledger
Goal: Follow Turns, a standalone feature (Controls > Follow): the view holds while you turn with a key, then glides back behind you, where no camera of ours has the view (standing, on foot, mounted, towns). The Auto-run Cam and the RP Walk Cam keep their own.
Code: Camera/FollowTurns.lua, Camera/Camera.lua (UpdateTurnFollow, OrbitQuiet, OnTurnKey), Camera/CameraScripts.lua (follower), Dev/FollowTurnsTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the Auto-run Cam hold and glide on a key turn? | forever | YES: held 34 deg, glided back (qf2a5) | run 3 |
| Q2 | Does the RP Walk Cam hold and glide on a key turn? | forever | YES: held 92 deg, glided back (qf2a5) | run 3 |
| Q3 | Why did "nothing happen" for the user? | forever | Because the user turned on foot: the feature only ran under the two cameras. Built the standalone. | run 3 + the user, 2026-12-23 |
| Q4 | Does the standalone hold and glide standing still, in the real game (CineMode off, Allow outside CineMode on)? | forever | YES: held 102 deg, glided back to 0 (qfc91, CineMode off, Allow outside on) | run 4 |
| Q5 | Does the orbit wake with the key (no lost first frames), and sleep again after? | forever | YES: the first sample already -12.9 deg with the key; ended at 0.0 (qfc91) | run 4 |
| Q6 | Does the status chip read Following / Idle / Auto-run Cam in charge in game? | forever | open: the Follow tab was not built when the step ran (lazy page); next time open the page first | run 4 |
| Q7 | Follow while turning at 45 deg: does the view follow with the key still held, start near 45 deg off, and end behind you? | forever | YES: glide began with the key down (first sample with it 65 deg off, sampled every 0.2 s, so it began near 45), view back at 0.0 after (q8e2b) | run 13 |
| Q8 | Running round a pillar corner (Ironforge) with Follow Turns ON: does anything of ours jump in one frame, or does the view cut and the camera pull in? (clip 15-05-29: a 60 deg one-frame cut) | forever | open: cornerOn | run 14 |
| Q9 | The same corners with Follow Turns OFF: does the cut / zoom collapse still happen (then it is the game's collision, not ours)? | forever | open: cornerOff | run 14 |

## Plan tree
Q4 yes -> done (confirm run is this run). Q4 no -> the log's gates line says which gate was shut; the orbit-awake and arming lines say if the engine part never ran.
Offline already proven (Tools/camera-sim, real Camera.lua): held, delay, speed, corners, steering, weave, rows off, tab off.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q6a70 | 2026-12-23 | followturns | nothing (test read the wrong state, gate misread) | all |
| 2 q707d | 2026-12-23 | followturns | cancelled before it ran | all |
| 3 qf2a5 | 2026-12-23 | followturns | Q1, Q2 | Q4: the feature did not exist yet |
| 4 qfc91 | 2026-12-23 | followturns | Q4, Q5 | Q6: the tab was not built (open it in the step) |

## Reevaluation before run 4
- Broke: the plan assumed the two cameras' glide was broken ("nothing happens"). Run 3 showed both work. The real gap was the missing feature.
- Unknown: Q4 (real game, CineMode off + Allow outside), Q5 (wake on the key, sleep after), Q6 (the chip). Nothing else: the engine is proven offline and the cameras in game.
- Covers: step 1 reads every gate and the chip; step 2 is one real turn standing, sampled every frame, which answers Q4 and Q5. Steps 3 and 4 (the cameras) are marked proven and left out.

## Run 5 (confirm of the 180 fixes, 2026-12-23)
- Built: drift fix (both engines integrate the speed really sent), a cut-short script follow finished by the orbit (ns.FollowFinish), tail on a clock (done 1.5 deg, last 15 deg in 1.2 s). Offline: camera-sim 179/179 incl. 51 'seq' 180 scenarios.
- In game this run only re-proves the standalone hold + glide (step 2) with the new tail; the camera steps stay proven (their glide code changed only in constants and the offset count).

## Run 6 (q877d, 2026-12-23): the Apple-style tab and the Recenter key
- Answered: the key (function call) glided the view at once past a +5 Wait (-94 -> -28 in 1.2 s). The picture's side: open (the tab was not built; step opens nothing).
- The user then said the key did nothing at all. Its wiring is proven offline (the binding's own code reaches ns.FollowRecenter). Cause found: the key only glided an offset OUR follow tracked; a view the mouse or the game turned has none.

## Reevaluation before run 7
- Broke: assumed the only off-angle view is one our follow tracks (a key turn). A mouse-turned view has offset 0, so the key did nothing.
- Unknown: whether the game's own follow swing (ns.CenterCamera, RECENTER_CVARS) runs from the key on Forever and ends; whether the key is bound and runs through RunBinding. The picture's side and the chip words still need the tab built.
- Covers: step recenterfree (hands off): a game camera turn our follow doesn't see, then RunBinding: RECENTER_CVARS goes active, then back. It cannot see the real camera angle (no API): the user's eye settles that. The picture side stays open until the page is opened by a step.

## Reevaluation before run 10
- Broke: runs 7-9 prove the swing STARTS and ENDS (cvars), never that the view ends up behind you; the angle can't be read. The user says the key still does nothing.
- Unknown: does the game's follow swing move the camera here at all (standing still, cameraSmoothStyle 2, yaw smooth 60)? What do the cvars read mid swing? Does the view end where it began?
- Covers: step shots: shots before, after a 90 degree view turn, 2.5 s and 6 s after the key, with the cvars logged at each; read by eye. It cannot say why if the view doesn't move: the cvar lines say whether the follow was really on.

## Run 11 (q4b14) and what it settled
- Shots: behind (1), turned 90 (2), then 3a, 3 and 4 after the key: identical to 2. The game's follow swing does nothing standing still (engine rule forever.camera.follow-standing-noop, which I did not look up first: the lesson is known.py before a camera plan). Q: does it move the view? NO.
- Fix: ns.ViewBehind = /cine behind's way (ResetView(5), SetView(5), blend style 1, zoom put back). Run 12 re-takes the same shots.

## Run 12 (q23eb): the saved-view way works
- Shots: 1 behind, 2 turned ~90, 3a (+1.5 s), 3 (+3.5 s), 4 (+7 s): 3a, 3 and 4 are back behind you, same as 1. Q: does the key put a standing view behind you? YES (ResetView 5 + SetView 5, blend 1, zoom restored). 0 errors, 0 blocked.
- Test gap: the step logs shots but no verdict (DONE 0 pass): a screenshot cannot be read by the game.

## Q10: the game's follow while moving (probe, 2026-12-24)
- Step moveFollow. The user: after a camera turn nothing brings the view behind you; would moving do it, forward, back, strafes?
- View read off a stationary NPC's plate (screen x, bearing minus facing), kept per segment. Per segment: view behind (ResetView/SetView 5), our own ~90 degree turn standing, Recenter's CVars (style 2, slow yaw) on, hold the key 4 s. Controls: standing with it on, forward with it off.
- Asks: does it swing for each direction, how fast, which way round, where does it end. Rows every 0.25 s are for offline analysis; verdicts say only that a plate was read and you moved.

- Answer (q0b95, run 8, Ironforge, Forever): with the game's follow on (style 2, yaw 45, held with ns.ScriptCenterCamera) the view swung round behind you after 4 s of moving forward, backward, strafing left and strafing right: all four "Yes, behind". Forward with it off: "No, stayed". Standing still with it on: no move (q7463 shots, same view after 4 s). Not measured: how fast, which way round. Runs 5-7 wasted: plate reading needs UnitPosition (group only), the follow's CVars were let go at once by the flight code (UpdateTaxi, now held with ScriptCenterCamera), shots in a crowd could not show it, one question asked with nothing to press.

## Recenter removed (2026-12-24)
- The user: "remove the keybind option if we cant make it good". After a mouse turn the camera angle is unknown (no API), so only a blend (ResetView/SetView 5, run q23eb) could work, not a glide at Speed. Key, button, ns.FollowRecenter, ns.ViewBehind, the binding and the steps recenter / recenterfree / shots are gone; the engine rule forever.camera.follow-standing-noop and the post-mortem keep what the runs taught.

## Reevaluation before run 13
- Broke: run 10-12 (q4666, q441b, qebfb) of Follow while moving. q4666: on our own turned view the game's follow swung while walking ("Yes, behind"); on a view the user dragged with the mouse: "swung after i stoped moving". q441b stuck (a WaitFor whose check was already true), qebfb never loaded (`//` is not Lua 5.1; luacheck did not say).
- Unknown: after a mouse drag, does the view swing while walking or only after the stop; was our follow on from the first step (the trace says); is it the game holding its follow off after a drag.
- Covers: step moveReal (mouse drag only): the walk traced every 0.25 s (style, ours, mouse buttons, speed), shots at 1, 2, 3 s of walking and after the stop, one question "when did the view swing". It cannot read the camera angle: the shots and the answer do.

## Reevaluation before run 14
- Broke: q0569 (a mouse-dragged view, walked about 2.5 s): ours was on from 0.26 s (style 2, mouse up), the view was still sideways at about 2 s of walking and behind within 2 s after the stop, with the style already back at 0. The user: "Only after I stopped". So the game's follow starts late or slowly and carries on after we put its style back. The walk was short and a shot a second left a hole in the trace.
- Unknown: how late it starts; whether the swing's speed (45 deg/s) is the lever or there is a fixed start delay; how long it carries on after the stop.
- Covers: step moveReal, three walks of 6 s on a mouse-dragged view, the swing at 45, 90 and 180 deg/s, traced every 0.2 s from the first step to the stop (no shots in between), a shot just after the stop and 2 s later, and when-did-it-swing answered each time. It cannot read the angle: the shots and the answer do.

## Reevaluation before run 15
- Broke: qba44 (a mouse-dragged view, 3 walks of about 5 s, the swing at 45, 90, 180 deg/s, traced from the first step): ours on throughout, style 2 throughout, mouse up, and the user said "Only after I stopped" each time; the shots were all after the stop. So the swing speed is not the lever, and every "Yes, behind" before (q0b95, q4666) was asked after the stop: none showed a swing WHILE walking.
- Unknown: does any game style swing the view while walking (4 Only when moving, 1 Only horizontal when moving, 2 Always); does a view we turned ourselves differ from a mouse-dragged one; what turns the view after the stop with the style already 0.
- Covers: step moveReal, four 6 s walks: mouse-dragged with style 4, 1, 2, then our own 90 degree turn with 2; each with shots mid-walk (1.5 s and 3.5 s) and after the stop, the trace, and the when-did-it-swing answer. It cannot read the angle: the mid-walk shots and the answer do.

## Reevaluation before run 16 (the reaudit)
- Broke: qcb4f. The question "when did the view swing" was answered about where the view ENDED, and I read the answers as "it does not swing while walking" (said so to the user, twice, wrongly). The mid-walk shots of qcb4f show the view turning while walking: style 2 at 1.5 s the character faces the camera, at 3.5 s it is side-on (about 90 deg in 2 s, the 45 deg/s set); style 4 turned partway. The crowd made the shots hard to read, and a person's answer is not a measure.
- Unknown: the real turn of the view in deg/s while walking and after the stop, for style 4 and 2, at 45 and 180 deg/s, on a mouse-dragged view and on one we turned.
- Covers: step moveReal. The view's turn is READ from the screen: the median sideways move of every visible nameplate every 0.1 s (a turn moves them all the same way, walking moves left ones left and right ones right), calibrated first with our own turn of the view at a known speed. Logged per 0.5 s while walking and for 3 s after the stop; verdict: it turned while walking. Four walks: mouse style 4, mouse style 2, mouse style 2 at 180, our turn style 2. It cannot read the angle itself (no API), nor anything with fewer than 3 plates in view.

## Reevaluation before run 18 (what starts the game's swing)
- Broke: qab26 (run 17). The shift estimate gave garbage (fixed UI, crowd, wide view), but the frames read by eye did answer: style 1 at 180 swung the view while walking (from about 1.6 s, behind at 2.3 s); style 2 at 90 and 180, on our turn and on a mouse drag, swung only round the stop; style 4 never. So the swing speed is not the main cause (I had said so to the user, wrongly). Table: Tools/follow-camera-plan.md. The walks lasted about 2.3 s, not 4: the box went as the user moved.
- Unknown: does style 1 repeat, and does its delay count from the style or the step; is style 2's swing set off by the stop or by the style going off (both came together in every walk; one walk had it on 0.05 s and still swung); how long the tail is after a cut; whether speed changes the delay; a mouse drag with style 1.
- Covers: step moveReal, 8 walks of 5 s, our feature off, the step writes the style itself: style 1 twice, on before the step, at 90, cut at 1.9 s, on a mouse drag; style 2 pulsed 0.05 s while walking, and kept on 2.5 s past the stop. The box stays up and says LET GO; a short walk is repeated once. Read with Tools/viewturn/sheet.py. It can't give degrees per second, only when the view turns and when it is behind.

- Answer (q9f10, 24 pass, 0 errors, all 8 walks read on film): style 1 ON BEFORE the first step swung the view from about 0.1 s, behind by about 0.8 s (one walk). Style 1 switched on 0.25 s after the step: no swing in 4 walks. Style 2 pulsed 0.05 s while walking: none. Style 2 kept on past the stop: swung at the stop, so the stop sets it off, not the style going off. Reading: the game decides at a start or a stop, by the style it has then; ours came 0.25 s too late. Open: the same after a mouse drag (that walk's view was nearly behind already), the tail (the cut walk never swung), and why one style 1 walk of qab26 swung from 1.6 s.

## Reevaluation before run 19 (the fix itself)
- Broke: the old way switched the style on 0.25 s into the walk, after the game had already decided; every run before 18 tested that. Now the style is held ready while nothing of ours has the view (Camera.lua, ns.MoveFollowCheck), and Follow Turns' own glide stays out while a swing can run (ns.MoveFollowQuiet). The simulator had modelled a swing at any moment of a walk, so it passed the broken way; it now models the measured one and failed the old code (90 deg off for the whole walk).
- Unknown: does a view you DRAGGED swing behind you as you set off (run 18's only drag proved nothing); is 120 deg/s nicer than 180; does a drag in mid walk get swung back at once or on the next walk; does Follow Turns' own glide work on a turn key while walking.
- Covers: step moveShip, 6 walks of about 4 s with the real feature on, filmed: three drags (180, 120, 180), a drag in mid walk, a plain walk after it, a turn key while walking. Verdicts: ready before the first step, never two movers in one frame, the turn held and glided. The film (sheet.py) says whether the view came round. Dry run against the real Camera.lua in the simulator before queueing.

- Answer (qb2bc, 15 pass, 4 fail, 0 errors; all 6 walks read on film, Tools/viewturn/qb2bc.mkv): YES, a view dragged with the mouse swings behind you from the first step: round by about 0.4 s at 180 (walk 1), about 1 s at 120 (walk 2). The two never ran together in any walk.
- Speed: the user kept 180, then felt it as a snap and chose 90 (2026-12-24). Simulator: 18/18 and 60/60 on both clients at 90. 90 from the first step isn't filmed; the user feels it in play.
- The 4 fails: (a) walk 3, a real gap: a turn key tapped between the drag and the first step had our hold keep the game's follow off as the game decided, so the drag would stay. Reproduced in the simulator (over 170 deg off), fixed (ns.MoveFollowKeepsReady), 3 new scenes. Not seen in game yet. (b) walk 6 began the same way (style 0 at the step). (c) walk 6 "16.8 deg off": read in the middle of our glide, which the film shows still running; the step now waits. (d) walk 4 had no drag in it, so what a drag in mid walk does is still open; the code is safe either way (both are scenes).

## Run 20, the one follower's probe (Tools/follow-camera-audit.md, step 2)
- Q11: may an addon call FlipCameraYaw, with any angle, and does the view move at once? Which sign follows MoveViewLeft? Nothing in the rules, logs or docs; Blizzard only ever calls it with 180.
- Q12: does turning the view back by FlipCameraYaw each frame, by what you turned, hold the picture still through a tap (the frame it happens)?
- Q13: does a counter-turn started in the turn key's own hook hold it still? How many frames after the key does your facing move?
- Q14: does cameraSmoothTimeMin 1 slow the game's swing of a view 40 degrees off?
- Q15: what does today's follow look like on the same taps (the audit's jerk, so far only calculated)?
- Tree: Q12 yes -> the follower sends FlipCameraYaw. No, Q13 yes -> it starts and stops the counter-turn in the key hooks. Neither -> soft start, taps under about 6 degrees go 1:1. Q14 yes -> a gentler swing after a drag, else left as it is.
- Broke: every film before was read by eye; analyze.py's estimate is fooled by the game's windows, a first patch reader by the crowd and by repeated frames.
- Covers: step cancel: hands off first (known turns, FlipCameraYaw 10, 3, 1 a frame, 0.25 a frame), one question, 12 taps (3 today, then key / flip+ / flip- in turn), one held turn, two walks. Read by Tools/viewturn/motion.py, checked on qab26's known turns (a still view reads 0.00, every turn the right way). Pixels a degree depend on the spot, so the step has its own known turns; a crowd spoils them: open ground, few people.
- Played offline first: Tools/camera-sim/drystep.lua (a player who lets go late, one who lets go early).

- Answer (qed1d, 17 pass, 0 fail, 0 errors, 0 blocked, standing in Elwynn; film Tools/viewturn/qed1d.mkv, every stretch opened):
  - Q11 YES: any angle, at once, allowed. + goes with a left turn, the other way from MoveViewLeft. 184 calls, 0.021 ms each.
  - Q12 YES: FlipCameraYaw(-what you turned) each frame: the picture moved 0.0 deg in all 3 taps and in the held turn.
  - Q13 YES, a little worse: from the key's hook the view held, trembling 0.1 to 0.7 deg a frame. Facing moves in the key's own frame.
  - Q14 NOT ANSWERED: both swings peaked near 199 deg/s and were done by about 1.8 s and 1.6 s, but walk 1's view started much further off than 40 deg, so they can't be compared. No sign that 1 slows it. Left as it is.
  - Q15: today's tap nudges the view 0.7 to 1.9 deg over 3 to 6 frames, stops, then glides (35 deg/s fastest, a small step back in 2 of 3). The audit's 180 deg/s jerk was wrong: it took our orders to show a frame late, and they show at once.
- By the tree: the follower sends FlipCameraYaw.
- Also seen, once: MoveViewLeftStart 0.84 s into a held turn put the view back about 145 deg in one frame, to where the turn began. Anything of ours that starts late in a turn may do this. The follower avoids it by never using MoveViewLeft.
- The reader was wrong at first (a held turn read 0): the game's windows voted "still" and players running past voted "moved". motion.py now leaves the windows out and counts still scenery. It reads too little in very fast turns (over about 150 deg/s): open the pictures for those.
- Still open for the confirm run: FlipCameraYaw while walking, mounted, in a fight, with a mouse button down, and on retail.
- Built since (2026-12-24, offline only): Camera/CameraFollower.lua. Simulator: all 323 scenes on Forever, the follow's own on retail; 12 random mixes with our count checked against the real view every frame. The confirm run also asks: does a click under 0.25 s leave the view where it was, and how long are your clicks and quick drags?

## Reevaluation before run 17 (a film instead of plates)
- Broke: q1e69. The plate sampler read nothing: nameplates refuse GetCenter in Ironforge ("Can't measure restricted regions", the same wall as `map back` on 2026-11-12, recorded in the rules and in camera-map-runs, and I walked into it again), 956 errors, all five plate verdicts FAIL. What the shots did show (all 13 viewed): at swing speed 180 the view was behind at 1.5 s of walking; with our own 90 degree turn at 45 it was still side-on at 1.5 s and behind after the stop; a style 2 walk at 45 was still turning 2 s after the stop (the user walked again).
- Unknown: the real start delay and turn rate of the game's follow in deg/s, by swing speed (45, 90, 180), by turn size (90, 180), by style (1, 2, 4), mouse-dragged against our turn, and the tail after we put the style back.
- Covers: step moveReal, eight walks. The game cannot tell an addon where the camera points, so the view is FILMED: `Tools/viewturn/record.py` (ffmpeg gfxcapture, 50 fps) runs beside the game, the step flashes the screen white at logged GetTime() moments to line the film up, and `Tools/viewturn/analyze.py` reads the sideways shift of the background (phase correlation) and turns it into degrees with the step's own MoveViewLeft turn as the yardstick. Checked offline on a synthetic film with a known pan: turn size 91 for 90, start 0.26 s for 0.25, rate 61 for 60, yardstick within 1.2%. Walks: a control (ours off), s2 at 45/90/180 on 90, s2 at 180 on 180, s4 and s1 at 180, and one you drag. Verdicts only say you walked, the follow went on (off in the control), the style came back; the numbers come from the analyzer.

## In fights (2026-12-24, the user: "Both Follow Turns and Follow while moving run in fights")
- Built: neither stops for a fight; the Show in row decides (a rule that leaves fights out keeps the count for the fight's end, as before).
- The user also saw: after a fight in which they moved the camera, the old heading came back. Simulator, old code: a flick under 0.25 s counts as a click, so the angle from before the fight was glided off a view no longer there (150 -> 80 deg); a real drag was noticed, but with the fight ending in mid walk the view stayed 130 deg off. Now the count lives about a second, not a whole fight. Not proven which of the two the user saw (their log's last fight has the drag noticed). Also fixed: both mouse buttons down, and steering with the mouse while it glides.
- Known, not from the rules: cameraSmoothStyle and cameraYawSmoothSpeed have no secure flag (forever-cvars.txt), so a fight should not block them.
- Open for the run: Q17 does FlipCameraYaw move the view in a fight, unblocked? Q18 do the two settings write in a fight, and does the game's swing run in it? Q19 does the fight's end move nothing?
- Tree: all yes -> done. Q17 blocked or no -> Follow Turns stays out of fights again and the row says so. Q18 no -> only Follow while moving stays out.
- Step: fight (one fight; dry run: drystep.lua forever late fight / early fight). It can't read the view's angle: two questions do.

- Answer (q6806, 4 pass, 1 fail, 0 errors, 0 blocked): Q17 YES, turns held up to 83 deg in the fight and glided back, the user saw it. Q18 half: the settings change in a fight unblocked, style 1 was on before the step, but the user saw no swing. Q19 not judged in game (a turn key pressed after the fight).
- Why it couldn't settle Q18: the test's fault. 150 samples ran out before the drag and the walk, nothing checked how they were done, and there was no walk out of a fight to compare.
- Next: step fightwalk: the same drag and walk out of a fight and in one, each done clean or again, a picture at each end. Out yes, in no: the game skips it in fights, so Follow while moving can't work there. Both no: not the fight, look at the swing at 90 deg/s. Both yes: done.
- Answer (qddd2, 0 errors, 0 blocked, both walks clean): the four screenshots, all opened, show the view side-on after the drag and behind the character about 1.5 s into the walk, out of a fight and in one, the minimap arrow the same way before and after (you did not turn, the view did). The user answered No to both. So Q18 by the pictures: YES. What the user saw instead is open: ask, don't run again first.
- The test's gap: it asked only yes or no, and had no picture of the way round (it takes about 1 s), so a No can't be told apart from "too fast to see", "not far enough" or "it came back off again".
- The user on qddd2: the test itself disturbed the view. Its log agrees: turning CineMode off cut a glide short (41 deg left), and the Shoulder Cam snapped on in one step during the walk out of a fight. So those two No answers don't count.
- Played by the user in normal fights with CineMode on (2026-12-24), asked about the turn, the walk after a drag, and the view staying put as the fight ends: "Feels right". Q17, Q18 and Q19 closed by that; Q19 has no logged run.
- Left as it is, the user's choice: CineMode turning off in mid glide, with Allow outside CineMode off, stops the view partway.

## The tab's picture with the arrow keys (2026-12-25)
- Built from Tools/follow-turns-keys-mock.html: seen from above you turn and the view holds; left and right light. The old picture had the view on the wrong side.
- Offline: Tools/offline/shoulderpage.lua (the turns, your own turn, off, the slider, no garbage), Menu Lab on both clients.
- Open for the run: Q20 do the keys and arrows draw in game as in the mock (desaturated ListArrow, turned)? Q21 does a real turn key light its key while Settings is open?
- Step: picture.
- Answer (qcb89, Forever, 2 pass, 0 errors, 0 blocked, both shots opened): Q20 YES, keys, arrows and the lit key as in the mock. Q21 YES, a real turn key lit its key with Settings open, and the picture turned with you. The demo ran left, right, rest in 7.4 s. Not run on retail (Menu Lab and offline only).

## The angle lost (2026-12-25)
- The user: "sometimes the follow turn heading gets really misaligned ... no matter how i turn the camera it always points my character left".
- Log: 15:23:07 "let go 64 deg off behind you" as CineMode went off; the shots of 15:23:11 to 15:23:29 are side-on. Which trigger made the user's own picture is not known (a drag at rest is not logged).
- Simulator, old code: 64 to 80 deg off through three turn keys after a stopped glide, a loading screen, a drag standing or walking. Fixed there: the next turn key brings the view round (saved view 5).
- Q22 does the blend work while walking, and end behind you? Q23 does it look right, distance and tilt? Q24 does the zoom asked in SetView's own frame end at your distance (no easing back after)? Q25 does /reload keep the view's angle at all?
- Tree: Q22 no -> walking, wait for the stop. Q24 yes and smooth -> use it, drop the easing. Q25 no (behind you after a reload) -> a reload no longer counts as lost.
- Steps: lostStand, lostWalk, lostZoom, lostReload, lostReloaded.
- Answer (q7f9e, Forever, 6 pass, 4 fail, 0 errors, 0 blocked, all 11 shots opened):
  - Q22 HALF: the blend runs standing and walking, but the user answered "Not behind" to both, and the shots agree. The hands-off step ended off as well.
  - Q23 not judged (it ended in the wrong place). Q24 YES: the zoom asked in SetView's own frame ended at 5.6, as before; the easing is dropped.
  - Q25 NO: side-on before the /reload, from behind after it. A reload counts as known again. Another loading screen: not checked, taken alike.
  - Also: the first re-center began by itself at the step's start (a turn key right after the login), which made "2 times" and a distance of 13.9 for the start.
- Guess, not proven: the saved view ends off by everything FlipCameraYaw did since the world loaded. Built on it: what we flipped is summed, and glided home once the blend is over.
- Q26 does it end off by the flips (shots offset 1, 3, 4, 6: behind, off, off, behind)? Q27 can the flips be taken back during the blend, for one motion (shots 7, 8)? Q28 do the drag and turn key end behind you now, standing and walking?
- Tree: Q26 yes and Q27 yes -> take it back during the blend. Q26 yes, Q27 no -> the glide after it stays. Q26 no -> the sum goes; shots 1 and 3 say what it ends at instead.
- Steps: lostOffset (hands off), lostStand, lostWalk. /reload first.
- Before that run, the simulator: a walk begun while the view is brought round had two movers, the blend and the game's swing (24 to 39 deg off there; how the game adds them up is not known). The game's follow is now held off during the blend: no swing starts. Not seen in game.
- Answer (qaad4, Forever, 7 pass, 2 fail, 0 errors, 0 blocked, all 14 shots opened):
  - Q26 YES: saved view with nothing flipped: behind; after a flip of 60: 60 off, twice; flipped back: behind.
  - Q27 YES: the 60 taken back during the blend: half way at 0.5 s, behind at the end. Built so.
  - Q28 behind you, standing and walking (the user and the shots), but "it looked bad" both times. Walking had nothing flipped (0.0), so there the blend alone looked bad: the two motions don't explain it.
- Open: Q29 what looked bad? Asked of the user, no run before the answer.
- Answer to Q29 (the user): "Too fast"; wants it slower and softer, ending where it does.
- Known: cameraViewBlendStyle has no speed (1 blends in 1 to 1.5 s, 2 jumps, 0 nothing). The smoothing settings were tried standing still on 2026-11-11, never during a saved view's swing.
- Q30 does one of these slow it: cameraCustomViewSmoothing 1, yaw and pitch smooth speed 30, smooth time 3 to 6, all of them, or SetView asked again every 0.2 s?
- Tree: one does -> use it, then tune the time by feel. Only "all" does -> split it. None -> no slower swing by the saved view: put the choice to the user (leave a dragged view till the next walk, whose swing is ours to slow, or keep today's).
- Step: lostSpeed (hands off, 45 s).
- Answer (q4363, Forever, 1 pass, 0 errors, 0 blocked, all 18 shots opened and compared by pixels): Q30 NONE. In all six swings the shot at 0.5 s is already the end picture (0 px sideways against 1.5 s and 5 s). So the plain swing takes under about 0.5 s here, not the 1.2 s taken before, and no setting tried makes it last to 0.5 s.
- The test's gaps: no shot of the view turned away (that it did turn is taken from q7f9e, the same call), and it ended side-on, not behind: the step did not log what was flipped before it (qaad4's rule would explain it, not checked).
- By the tree: no slower swing by the saved view. The user chooses for a dragged view.
- Idea for the other half, not built: a glide cut short (the logged case, 64 deg as CineMode went off) has a KNOWN angle. Keep it instead of losing it, and the next turn key glides it home at the user's own Speed; the saved view is then only for drags.
- The user (2026-12-25): "Wait for the walk. Drags come round slowly as you set off; cut-off glides finish at your speed". This replaces "after drags too" for drags.
- Built: the saved view is out of Follow Turns. Dragged: a turn on the spot leaves the view where it is, the next walk's swing (90 deg/s) brings it round. Cut short: the angle is kept and the next turn key glides it home; a drag, a camera of ours or a walk's swing meanwhile forgets it. Follow while moving off: turns glide as before the fix.
- Q31 does a dragged view stay through a turn key and come round on the walk, slowly enough? Q32 does a cut-short glide finish on the next turn key, slowly enough?
- Steps: lostWalk, lostCut. The earlier lost... steps (q7f9e, qaad4, q4363) are gone with the saved view; their logs are in Tools/tests/logs.
- The step cuts the glide by the tab's switch; CineMode ending takes the same way out ("off here") but is not itself pressed.
- Answer (q6341, Forever, Stormwind, 1 pass, 3 fail, 1 skip, 0 errors, 0 blocked, all 6 shots opened):
  - Q31 HALF: the view stayed through the tap (seen in the shots) and came round on the walk, but the user: "partly behind but not all the way". Measured from the two walking shots: the walk goes about 12 degrees left of the view's middle; the left tap (0.08 s at 180) had left about 14 of ours on that side.
  - Reading: the game's walking swing ends off by all FlipCameraYaw did, as the saved view does (qaad4). One run, a match of size and side, not a proof. It would also explain the user's first picture: a cut-short glide of 64 left the view 64 off through every walk till a reload.
  - Q32 NOT TESTED, the test's fault: the angle was still lost from the step before, so there was no kept angle. Why the walk had not cleared it is not known (the log had ended). Now this step runs first, and walks first if lost.
- Simulator: its swing now ends off by our flips. The code of q6341 fails there by exactly the turn held (24 and 39 deg); fixed by taking the flips back evenly during the swing (60 deg/s, 1 to 2.4 s).
- Q33 does the walk end right behind you after a half-second turn (about 90 of ours) with the flips taken back? Q32 again.
- Tree: Q33 yes -> done for drags, write the rule as tested. Q33 no and off by about 90 -> the taking back moves the view, not the swing's end: do it after the swing instead. Off by something else -> film the walk.
- Steps: lostCut, lostWalk.
- Answer (q70b9, Forever, Elwynn Forest, 5 pass, 0 fail, 0 errors, 0 blocked, all 6 shots opened):
  - Q32 YES: 72 degrees kept, glided home on the next turn key (fastest 99 deg/s), from right behind in the shot; the user: Yes.
  - Q33 YES: 133 degrees of ours taken back during the walk's swing; right behind 4 s into the walk; the user: Yes.
  - What it does not prove: that the game's swing keeps our flips. A swing that ignored them could end behind you too. The rule stays inferred.
  - Not covered: a fight, mounted, retail, a loading screen other than /reload.
- The log wrote a line a degree; now one per 30 degrees of ours.

## Follow Turns over the Auto-run and RP Walk Cams (2026-12-25)

- The user: "Remove both switches; Controls' Follow Turns runs there. Existing players' setting stays". The two cams' own follow is gone; the one follower turns the view, their script's sway waits while it is off behind you.
- Offline: the simulator's follow and seq scenes for both cams. Found there: a fight ending the cam mid glide left the view hanging 3.9 s (the quest camera's zoom back held the view); fixed, 0.0 s.
- Q34 does the view hold and glide home over the Auto-run Cam, its sway waiting meanwhile? Q35 the same over the RP Walk Cam? Q36 does it look smooth where the sway hands over and takes back?
- Tree: glides but looks bad -> read the samples at the hand-over (sway waits true/false, off, zoom). Not behind -> gates and "rides" at the key.
- Steps: run, walk (two real turns).
- Answer (q7acf, Forever, Elwynn Forest, 12 pass, 0 fail, 0 errors, 0 blocked):
  - Q34 YES: 117 degrees off on auto-run, glided home (fastest 120 deg/s), the sway waiting all along; a second turn did the same. Q35 YES: 84 degrees on the RP walk. Q36 YES: the user: Yes, twice.
  - Not covered in game: Retail, mounted, a fight starting mid glide (simulator only).

## The picture cut from the side (2026-12-26)

- The user, a screenshot: a druid in Cat Form was cut at its head once the picture turned it side-on. Cause: the model sat in a 128 x 128 frame, and a model is cut at its frame's edges.
- Built: a frame twice as big round the same middle, SetCamDistanceScale(2) (Camera/ControlsPage.lua). Only this picture turns you; the others keep theirs.
- Q37 is all of the cat in it from both sides? Q38 are you drawn as big as before (the call halves the model, by its name only: not known)?
- Tree: Q38 no -> tune the scale from the two "from behind" shots. Q37 no with Q38 yes -> a bigger room.
- Step: sideform.
- Answer (qcaa3, Forever, Tanaris, Cat Form, 1 pass, 0 errors, 0 blocked, all 4 shots opened):
  - Q37 YES: nose to tail in the picture from both sides, with room left. Q38 YES: from behind, the body is as tall as with the old frame.
  - Not covered in game: Retail, Bear and the other forms, mounted.

## Running with the right mouse button held (2026-12-26)

- A player (client and version not given): after playing with the settings, W and the right mouse button held runs "40 degrees left, or 15 degrees right", and it stays at that angle.
- Known: a glide stopped partway leaves flips behind (q6341, qaad4). The follower's taking back (ea088986) runs only on a walk without the mouse on the camera, so this case may not be covered. The simulator takes it for granted that the right button puts the view behind you: never seen in game.
- Q39 does the right button's press still turn you to the view with 60 flipped, or by 60 too little? Q40 the same after a key turn with the button pressed in mid glide, today's code: straight or at an angle?
- Tree: Q39 too little -> the game keeps the flips apart; take them back when steering begins. Q39 right and Q40 straight -> not this; ask the player for /cine log. Q39 right and Q40 at an angle -> read the samples at the press.
- Step: steer (four short runs, one question).
- Answer (q10dc, Forever, Tanaris, on foot, 2 pass, 1 fail, 0 errors, 0 blocked, all 6 shots opened):
  - Q39 TOO LITTLE, by all of it: with 60 flipped the press turned the character 0.0 degrees and it ran side-on to the camera with the button held; flipped back, straight again. It is the player's picture. Rule forever.camera.right-button-keeps-flips.
  - Q40 NOT TESTED, the test's fault: "Hold LEFT" (the arrow key) was read as the left mouse button, no turn key was seen, nothing was flipped. So "Yes, straight" there proves nothing. The prompt now says the key on the keyboard.
  - By the code (not seen in game): turning with the mouse in mid glide drops the count and leaves its flips. v2.1.74 never takes them back; main does only on a walk without the mouse on the camera.
- The simulator still puts the view behind you at a right press whatever was flipped: to correct with the fix.
- Next: the fix (flips taken back while you steer with the right button too), then steer again; new there: does flipping back WITH the button held bring the view round without turning you?
- Built (2026-12-26, card Tools/audits/2026-12-26-follow-turns-steer.md): while you steer, what we flipped is brought round by the same spring. The simulator's right button keeps our flips now; the old code ran 70 degrees off there, held and after.
- Q41 does FlipCameraYaw with the right button held bring the view round without turning you? Q42 does it look soft, and do you then run straight (Q40 again)?
- Tree: Q41 turned too -> take the flips back just before the press counts, or as it is let go. Q42 bad -> which half: the start or the way round.
- Step: steer, one run (the three with a known flip are proven, q10dc). The view holds 2 s after the key, so all of the turn is still in it at the press.
- Answer (q5f1d, Forever, Elwynn Forest, on foot, 3 pass, 1 fail, 0 errors, 0 blocked, both shots opened):
  - Q41 YES: 128.9 degrees of ours at the press, 0.3 left 3 s into the run, and the minimap arrow points as it did at the press (99.75). The logged "turned you 0.0" was read 0.2 s after the press, before anything moved: it proved nothing, and now it is read at the shot.
  - Q42 / Q40 YES, the user: came round softly, ran straight.
  - The FAIL is the test's: forward and the button went down together, the walk had handed the count over (off 0) with 128.9 still flipped. It reads what we flipped now.
  - Not covered in game: Mouse Look, a fight, mounted, retail.

## A turn soon after steering with the right button (2026-12-27)

- The user, a clip (2026-12-27 08-39-58): "follow turns isnt working despite it set to always", "it can take a few secs to kick in sometimes". Measured frame by frame: running from about 2.8 s; the turn at 4.67 s took the view along at full key speed from its first frame; the turn at about 5.6 s glided.
- Cause: the 2.5 s wait for the game's swing (Camera.lua, MoveFollowQuiet) counted steering with the right button as a drag, in the same walk and for the next one. Not in the log: the mouse before the clip. No "angle is lost" line came at that turn, which a left drag would have written.
- Fixed: steering let go with the view behind you ends the wait (ns.MoveFollowSteered). A left drag keeps it (the user's decision of 2026-12-25).
- Offline: sim.lua "steered:" (16 scenes: the old code fails all, the new none, both clients) and "still waits:" (3, both pass). drystep.lua late / early steered; the old code fails both turns there.
- Q48 does a turn key right after steering in mid run hold the view in the real game? Q49 the same just after setting off again? Q50 does it look right?
- Tree: the numbers yes, the user no -> the game moves the view after steering too: film it. Q48 no -> read "waiting" and the let-go: a hook that came late. Q49 no alone -> what stamped a drag while standing.
- Step: steered (two turns, one question).
- Not covered in game: both buttons, Mouse Look, a fight, mounted, retail.
- Answer (q1c9b, Forever, Tanaris, on foot, 0 pass, 1 skip, 0 errors, 0 blocked): NOTHING, the test's fault. The user did as asked; the box said "hold LEFT" (their only turn-left key is the left arrow), most likely taken for the left mouse button, as in q10dc. The log has four steers and no turn key after any. The step logged no presses, so which button it was isn't proven.
- Changed: the keys by their whole names, either way round; the box says what it has seen so far; every press logged. Q48 to Q50 still open.
- Answer (qbe94, Forever, Tanaris, on foot, 3 pass, 0 fail, 0 errors, 0 blocked, no shots):
  - Q48 YES: the key 1.17 s after steering, 99% of the first 16 degrees held out of the view, 0.5 off 2.5 s later. Q49 YES: the key 1.49 s into the next run, 100%, 0.4 off. Q50 YES, the user: Yes.
  - followMoveHold was on in the save during it. Replayed offline with it on and off: without this fix both turns fail either way, with it both pass either way.

## The view dragged in mid run (2026-12-27)

- The user: "while running i sometimes adjust the camera and its annoying to have it snap back right away"; wants it held for x seconds, or till you stop moving.
- Known: the follower lets go on a drag, so what brings the view back is thought to be the game's own follow, held on by Follow while moving (style 1, 90 deg/s). Camera.lua had it as not known; qb2bc's walk 4 had no drag in it. A style switched on 0.25 s into a walk did nothing (forever.camera.follow-decided-at-start); on before the first step it swings (qb2bc).
- Q43 does the game swing a view dragged in mid run back as the button is let go, and is that the snap the user means? Q44 does style 0 written as the button goes down hold it for the rest of the run? Q45 does swing speed 1 hold it, and does 90 written 3 s later let it come round in the same run? Q46 does style 1 written 3 s later bring it round in the same run, alone or with a hair of a camera turn? Q47 held till you stop, style 1 written at the stop: does it stay as you stand, and come round on the next run?
- Tree: Q43 no -> not the game's follow; read the lines (ours, flipped, camera) for who moved it. Q44 or Q45 yes, Q47 yes -> "until you stop moving" can be built. Q45 yes -> "x seconds" too, by the speed. Q45 no, Q46 yes -> "x seconds" by the style (and the nudge if only that did it). Both no -> no x seconds in mid run: only "until you stop". Q44 and Q45 both no -> the style must be off before the drag: not buildable this way.
- Step: midDrag (five short runs, the same drag in each; one question). Played offline first: drystep.lua forever late / early midDrag, 0 failed.
- Not covered: the right button, mounted, a fight, retail, the Auto-run and RP Walk Cams.
- Answer (q4a21, Forever, Tanaris, on foot, 2 pass, 1 skip, 0 errors, 0 blocked, all 4 shots opened):
  - Q43 YES: style 1, speed 90, nothing of ours off or flipped, no camera of ours; side-on as the button was let go, from behind 2 s later, still running. The user: "it came back right away which is the issue", and the way back was smooth.
  - Q44 to Q47 still open: the user used Skip step at run 1's question, which skips the other four runs too. Run 1 is marked proven; the next run asks for the four alone.
- Answer (q3dc4, Forever, Tanaris, on foot, 8 pass, 0 fail, 0 errors, 0 blocked, all 17 shots opened; where the view is, read off the shots):
  - Q44 YES: style 0 as the button goes down held the view side-on for the rest of the run, 3 runs of 3.
  - Q45 NO: with swing speed 1 written as the button went down the view was behind you 2 s later all the same.
  - Q46 NO: style 1 written 3 s after the let-go, the view still side-on 2.5 s later and as you stood, alone and with the nudge.
  - Q47 YES: style 1 written at the stop: side-on as you stood, from behind 3 s into the next run.
  - So: "When you stop" can be built; "After a wait" can't, in the same run (CameraOrSelectOrMoveStart, the press that sets the swing off, is protected; the saved view comes round in under 0.5 s, turned down by the user 2026-12-25).
- Settings mock (not built): Tools/follow-turns-hold-mock.src.html, A three picks, B one slider. USER DECISION 2026-12-27: A (Camera comes back: Right away / After a wait / When you stop); nothing built until Q44 to Q47 are read. Then, the same day: "Build it", two picks, Right away or When you stop.
- Default (the user, 2026-12-27): When you stop, for existing players too.
- Built (2026-12-27): followMoveHold (off: Right away), Camera/Camera.lua's m.Hold / m.Style: the style goes off as the left button goes down in mid run (at once; 0.25 s in while the run's own swing goes, so a click never cuts it), on again at the stop. Right-button steering doesn't count. Simulator: 16 "hold:" scenes on both clients, 412 follow scenes in all, 0 failed.
- H1 does the real feature hold the view for the run and as you stand, and bring it round softly on the next run? H2 is the row right on screen, saved by its clicks, greyed with Follow while moving off?
- Tree: H1 no and style 0 in the lines -> the press was too late: write it before the game's own press. H1 no and style 1 -> what gave it back (the lines say when). Bad motion -> the swing's speed on the next run.
- Steps: holdRow (hands off), hold (one run, one question).
- Run 3 (qee0c, Forever, Tanaris, on foot, 10 pass, 0 fail, 0 errors, 0 blocked, 7 shots opened; queued as Q48/Q49, renamed as the steering section has those). H1 YES: from the side for 5 s of running and as you stood, behind you 3 s into the next run; the user: Yes. H2: on screen, clear, saved by its clicks, but NOT greyed to the eye: disabled only, and the check asked just that.
- Fixed after it: the kit's picks dim as they're disabled (UI/CardKit.lua); both checks read the alpha now. Offline only, not seen in game: holdRow stays unproven (hands off).
- Not tried in game: mounted, in a fight, retail.

## Camera comes back: When you turn (2026-12-28)

- The user: "i only expect this mode to work with a keybaord turn and not when i use the mouse to move forward". Their forward is mouse button 5. Plan: Tools/follow-turns-keys-plan.md; built on their "build", the default for existing players too.
- Built: followMoveKeys (over followMoveHold; Right away wins), Camera/Camera.lua's m.byMouse / m.Rest: a drag let go puts the game's follow off before the first step, a turn key puts it on again.
- Offline: sim.lua 20 "keys:" scenes on both clients, 0 failed; the old code (f51b2fc9) fails 11 of them, the other 9 are same as before (forever). shoulderpage: the three picks and what each saves.
- K1 does a view dragged standing stay through a run begun with the player's own forward key? K2 does it come round on the run after a turn key? K3 is the third pick on screen, lit, saved by its click?
- Tree: K1 no and style 1 in the lines before the step -> what gave it back. K1 no and style 0 -> not the game's follow: who moved it. K2 no and style 1 before the step -> read lost / flipped. K3 no -> the row's width.
- Steps: holdRow (hands off), keys (two runs, one question). Played first: drystep.lua forever late / early keys, 0 failed.
- Known, not handled: a drag shorter than 0.25 s counts as a click, so the view still swings back after one.
- q9807 (forever, 2026-12-28 19:02): 12 pass, 0 fail, 0 errors, 0 blocked, 8 shots opened. K1 yes: style 0 from the let-go through the run, side-on in the shot. K2 yes: style 1 at the turn key, behind in the shot 3 s into the run. K3 yes: lit, saved, one line.
- Both runs were on UP, not mouse button 5 (the step asked for UP).
- Not covered: a run begun with button 5 in game, retail in game, mounted, a fight, the button-5 press while the drag is still held.
