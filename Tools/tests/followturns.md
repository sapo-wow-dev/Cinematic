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
