# Shoulder Cam: Vertical offset's tilt eased out when one of our cameras starts

Asked 2026-12-10 ("when starting a cam the new vertical offset is not smooth"); the user chose "All but death": our cameras ease the tilt out with the side offset, the death camera still cuts it (drive.tilt.Cuts). Fix card: Tools/audits/2026-12-10-shoulder-tilt-cameras-ease.md.

## Settled
- q5c34, qe773, qbef3 (forever, shoulderpage camera): the idle camera no longer cuts the tilt; the pad rises from 0.20 while the offset eases out, and comes back from where it got to. The idle camera's own time is long (the offset 87% in 1.5 s after it starts).
- qbef3: the user saw "not really a jump but start wasn't smooth", then picked "Small steps / stutter". Cause from the log: the pad moved in hundredths, a new one every 0.3-0.6 s on that slow ease (0.20 0.20 0.21 0.21 0.22...), each a ~0.3 s glide (rule forever.dynamicpitch.write-glide): move, stop, move.

## Reevaluation before run 4
- Broke: runs 1 and 2 were test bugs (a fixed 3 s wait caught the way in unfinished; a 3-step count too high for the idle camera's slow ease; the way back expected the off pad, true only after a cut; the pad's hundredth step as the zoom comes back). Run 3's checks all passed, but the user's eye found the stutter no check measured: the checks counted steps, never the gaps between them.
- Unknown: Does the game keep a thousandth pad as written (GetCVar reads "0.215")? Does the start look smooth with a write every POLL? Does the end (coming back in) look smooth too?
- Covers: yes. The camera step's new verdict reads the pad back in thousandths while easing; its question (with Show again) asks for the start and the end by eye. Nothing else is open.

## 2026-12-10: Vertical offset jitter (qbef3 stutter, qc39d/q942a jump, "a lot more jittery")
Fixed offline in the Shoulder Cam sim (Tools/shoulder-sim, camall + camstart, build_sim.py zero new fails):
- A: our cameras' zoom asked in steps 0.1 s apart; each ask moves the tilt at once (rule zoom-snap), the pad written each POLL glides back: a sawtooth (AFK back 32 px/s vs 3.7 at 0%). Now asked every frame in hundredths while the tilt's on (Core.lua ns.ZoomAsk, CameraScripts/QuestCam StepZoom).
- B: the pad written each POLL (0.2 s): now each awake frame while it eases (drive.tilt.Step).
- C (model only, not proven): tilt on + pad in one frame glides the pad from the old one (sim: 15 px ticks). Now, paused all the way out, the pad stays ours at the tilt-off pad, so the tilt comes on with the pad already there.
- Issue 2 (the jump at the start, qc39d/q942a): no cause in the sim. Not known.

### Questions (this run)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the pad move you with the tilt off? (the kept pad rests on "no") | forever | open | tiltprobe 1 |
| Q2 | A pad written in the frame the tilt comes on: does it glide from the one before? (C) | forever | open | tiltprobe 2-3 |
| Q3 | Does the tilt add to the camera's own pitch? | forever | open | tiltprobe 4 |
| Q4 | Do zoom asks of 0.01/0.02/0.05 a frame land in full? | forever | open | tiltprobe 5 |
| Q5 | The idle camera's start and end smooth by eye with the fixes? | forever | open | camera |
| Q6 | A camera's zoom back (Vista, walked out of) smooth by eye, asked in small steps? | forever | open | vista |

### Plan tree
- Q1 yes -> the kept pad moves you while paused: give the pad back while paused again, and write the tilt a frame before the pad on the way back instead. No -> keep.
- Q2 yes -> C is real: the kept pad is the fix (proven by step 3's no move). No -> the kept pad is harmless; keep (cheaper than a lead).
- Q3 yes -> the tilt follows pitch: the sim's model needs the pitch term (tilt.lua), and the pause on mouse-look may matter. No -> nothing.
- Q4 short (as 0.05 came up 0.04) -> set ns.ZOOM_ASK_STEP to 0.1 (whole tenths), rerun camall. Full -> keep 0.01.
- Q5/Q6 not smooth -> replay the frames (sim.lua replay) and compare with the model before any change.

## Reevaluation before run 4 (this session's run 1, the ledger's run 4)
- Broke: the user's eye found jitter and a jump the checks never measured; the sim had no zoom-snap or same-frame glide in it. Now it has, and camall pins the jitter.
- Unknown: Q1-Q6 above; also whether GetCameraZoom gives the goal or where the camera is (the zoom frames on the way back show it), model size, mounts, retail (not in this run: Forever on foot first).
- Covers: camera = Q5, vista = Q6 (and the zoom frames), tiltprobe = Q1-Q4. Mounted, retail and other model sizes are left out: the reports were on foot on Forever.

### Runs (this session)
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q7ecd | 2026-12-10 | shoulderpage 7 8 9 | Q5: pass 3 (outdoors) all PASS, pad 0.20 -> 0.208 in thousandths and back, you saw Smooth (step 7 proven). Passes 1-2 were "paused indoors" in Stormwind: no tilt, every check failed. | Q1-Q4, Q6: step 8 crashed (test bug: the Vista camera started in the frame /sit went, the first check stopped the recording before any row; ShoulderCamTest.lua indexed rows[0]). Fixed: a row before each check, a few rows before /sit; every tilt step now waits (asking) till nothing pauses the Shoulder Cam. The console's "x142 pad" is every pad write of the run grouped (the kit turns numbers into #), not one value fought over. |
| q80c4 | 2026-12-10 | shoulderpage 8 9 | Q6: you saw the Vista camera Smooth; its zoom back asked in all 218 frames (0.09 at most), back to 4.97 (step 8 proven; its "back in" FAIL was the test's 7 s window, pad 0.247 still falling). Q1: NO, the pad does nothing with the tilt off (rule forever.dynamicpitch.pad-inert-tilt-off). Q2: NO glide from the pad before (+0.042 vs +0.038, both 90% by 0.31 s; rule forever.dynamicpitch.tilt-and-pad-one-frame): C was the sim's mistake, and the kept pad is harmless. Found: the tilt on at the curve's tilt-off pad (0.616 at 8 yd) still lifts this druid ~0.04 of half the screen. | Q3 half (tilt on: +0.313 over the pitch move), Q4: the bubble faded (~12 s) before the tilt-off pitch trace and the trace summed its "no bubble" text (test bug). Fixed: Trace takes numbers only, the probe says its line again by a click when the bubble's gone, parts 1-3 proven, settles 0.8 s. |
| qdaeb | 2026-12-10 | shoulderpage 9 | Q3: YES, the tilt follows the camera's pitch (+0.425 with it on, -0.174 off; rule forever.dynamicpitch.follows-pitch). Q4: hundredths don't land: 0.01 went 0.02, 0.05 went 0.04; 0.02 and 0.1 exact (rule forever.camera.zoom-ask-fiftieths). Step 9 proven. | - |

### After the runs (2026-12-11)
- Q4 -> the plan tree's "short" branch, refined: asks in fiftieths (ns.ZOOM_ASK_STEP 0.02), not tenths; the sim's world.lua lands asks as the rule says and camall fails if ours leave the fiftieths.
- Q2 NO -> tilt.lua's model fixed (the pad taken as written while the tilt's off; glide checks for both q80c4 traces). With it the sim showed a real bug: at the Shoulder Cam's turn-on the per-frame pad step waited for the POLL (k 0) and the pad dropped 0.065 in one write after 0.2 s still. Fixed (drive.tilt.ours gate); camstart turn-on smooth, longest still 0.02 s.
- Q3 YES -> the sim has no pitch term: NOT KNOWN how it scales; a sim-improvement job.
- Open: Tele's "during" in camall: a ~1.5 px 25 Hz flutter on its slow end, from the game's fiftieth grain (the only asks that land exact). The user's call.
- Issue 2 (the jump at the idle camera's start, qc39d/q942a): not seen in q7ecd's pass 3 (Smooth), no cause in the sim. NOT KNOWN; the pitch rule is one candidate, unproven.
- 2026-12-11: the user accepted Tele's flutter: in build_sim.py's KNOWN with its reason; build_sim.py exits 0, no new fails.

## 2026-12-11: the tilt and the camera's own pitch (the sim's pitch term)
Run qdaeb's one pitch move can't fit a pitch term: one angle, one pad, one zoom. And its trace shows more than a slope: with the tilt on, 0.124 -> 0.446 of half the screen in the move's FIRST frame (~230 px), then ~0.003 a frame to 0.549; with it off, -0.055 in the first frame, then ~0.0055 a frame. Whether every move's start does that (a turn too; our cameras' eased starts, restarted up to 20 times a second by Camera.lua MoveAxis) is what decides whether pitch explains issue 2 (jumped as it started, qc39d/q942a at 8.71 yd; q7ecd's Smooth was at 4.95 yd, where the tilt's drop is a seventh as big).

### Questions (this run: shoulderpage tiltpitch)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q7 | Is qdaeb's first-frame jump real (again at 8 yd, pad 0.2)? | forever | open | tiltpitch, first pair |
| Q8 | How the pitch's move scales with angle (3.75 / 12.5 deg), pad (0.2 / 0.4 / off) and zoom (5 / 15) | forever | open | tiltpitch |
| Q9 | Does an eased start (from 0.5 deg/s, restarted each 0.05 s) or a speed change mid-move jump too? | forever | open | tiltpitch |
| Q10 | Does a turn (yaw, eased, as the idle camera starts) move you or jump with the tilt on? | forever | open | tiltpitch |

### Plan tree
- Q7 no (no first-frame jump) -> qdaeb's was a one-off; fit a slope per degree only.
- Q7 yes and Q10 yes (a turn's start jumps too) -> the idle camera's first turn (+0.02 s after it starts) is issue 2's cause: model the start jump in tilt.lua, camstart should then show it; the fix is ours to find (a start at the tilt's off, or the tilt out first).
- Q9 yes (eased or restarted starts jump each time) -> every MoveAxis restart jumps: camall's jitter with the tilt would be far worse than the sim shows; model it per Start call.
- Q8 -> the sim's pitch term: height change per degree, per pad and zoom, straight lines between.

### Runs (2026-12-11)
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q89ff | 2026-12-11 | shoulderpage tiltpitch | Q10: NO, a turn never moves your height (18 traces, 0.000 each, 5 and 15 yd, tilt off / pad 0.2 / pad 0.4). Q9: eased starts move little in their first frame (0.038 at most); plain starts jump (up to 1.1 of half the screen) with the tilt OFF too, so the jump isn't the tilt's. Q7: qdaeb's +0.32 first frame did not repeat (-0.009; its way back -0.098). | Q8: no fit. Sizes don't follow the angle, a move and its way back don't land in the same place, and you moved during part of the run (not logged when). The step's "first frame" read +0.000 for all (test bug: it compared the call's own frame). Fixed: first frame = the frame after the call; each trace now marks and drops one taken while you moved. |

### What pitch explains (2026-12-11)
- Issue 2 (the idle camera "jumped as it started", qc39d/q942a): NOT pitch. The idle camera starts with a turn (camstart: turn +0.02 s, no pitch), and a turn doesn't move your height with the tilt on or off (q89ff). Issue 2's cause is still NOT KNOWN.
- Our cameras that pitch (Tele: teleLevel 15 deg down over 5 s; Death -30; Quest questCamLower, 0 by default) do move your height as they pitch, with the tilt on more or the other way. They start eased, which q89ff shows moves little in the first frame, so it reads as a slide, not a jump. How big the slide is per degree: not fitted, so camall doesn't include it.
- The sim (tilt.lua) has no pitch term and says why. A fit would need a tracker that tells the game's own pitch-start jump (seen with the tilt off) from the bubble's, and the camera put back to a known pitch before each move (the pairs drifted).

## 2026-12-11: Tele (Hearthstone) stair, camall's last fail
- Cause (sim): with the tilt on, the steered zoom asks a fiftieth a frame (ns.ZoomAsk), but the zoom speed was held at 1.3x the path + 0.3, so the camera landed each fiftieth in one frame and stood still between. As the Hearthstone's zoom slowed (path ~0.7 yd/s, 0.014 a frame), asks came 2 frames in 3: a 1.4 px stair at ~25 Hz (camall rough 18.6 vs 9.6 px/s with the tilt at 0, 2 turns). About 0.8 px of each step was the camera's own landing, 0.6 the tilt's share snapping by the goal (rule zoom-snap, the game's).
- Fix (CameraScripts.lua StepZoom): with ns.SmoothZoomOn, the speed held at the path's own, no headroom: the camera glides through the asks. Sim: rough 12.1 vs 9.6, 0 turns, the zoom still ends on its goal (4.036), its lag behind the goal no bigger (0.139 vs 0.145 yd). build_sim.py: zero fails. speedwrites.lua all pass. scriptspeedmatrix (8 FAIL) and camera-sim forever all (2 of 45) fail the same with the fix and without it: not from it.
- Not known: whether the game's camera glides at cameraZoomSpeed as world.lua has it, when the speed is just the path's (in game, a speed under the path's would leave the camera behind till ZOOM_SETTLE_SPEED). QuestCam.lua's steered zoom keeps its own speed (not changed).

### Questions (this run: shoulderpage telezoom)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q11 | With the speed at the path's, does the Tele zoom glide (no still frames between moves as it slows)? | forever | open | telezoom |
| Q12 | Smooth by eye as it slows? | forever | open | telezoom |

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q21da | 2026-12-11 | shoulderpage telezoom | - | Q11-Q12: test bug, a Lua error before the camera started (the step passed "script:tele", PlayCameraScript wants the script). Fixed: ns.CameraScriptToPlay("tele"), that call played offline in the sim's stand-in first (8 -> 4 yd; still frames from 3 s: 49% before the fix, 9% with it; the step allows 25%). Requeued as qafb4. |
| qafb4 | 2026-12-11 | shoulderpage telezoom | Q11: NOT as the sim said. With the speed held at the path's (0.30-0.61 yd/s, read back each frame), GetCameraZoom still moved in whole fiftieths in single frames (~12 ms) and held 1-3 frames between: still between moves in 58 of 221 frames from 3 s (26%; the step allowed 25%; the sim 9%). So in game a 0.02 ask isn't glided at cameraZoomSpeed as world.lua has it: either the camera lands it at once, or GetCameraZoom reports the goal, not the camera. NOT KNOWN which. Q12: no answer. You pressed Show again, the replay "nothing happened" (your report), and its PlayCameraScript return wasn't logged (test bug). | Q11's cause (camera or readout), Q12. |

### Reevaluation (after run 3, qafb4)
- Broke: q21da was a test bug (a script name passed where the script was needed). qafb4's replay didn't play and nothing logged why. The fix itself rests on world.lua gliding a small ask at cameraZoomSpeed, and the game's zoom readout didn't glide.
- Unknown: whether GetCameraZoom is the camera or its goal while a small ask lands. If it's the camera, the game lands fiftieths at once and the Tele stair is the game's: no speed setting can smooth it. If it's the goal, the fix may work and only the readout steps. One measurement would tell: your height (the bubble, as tiltprobe reads it) each frame during asks of 0.02 at 0.3 yd/s vs 20 yd/s.
- Covers: no in-game proof of the Tele fix yet. The CameraScripts.lua change is offline-proven only, on a model the game's readout disagrees with.
- 2026-12-11, after qafb4: the speed change taken out (your OK, "Yes, take it out"). CameraScripts.lua is as committed; camall's Tele "during" FAIL is back (18.6 vs 9.6 px/s) and stays open till Q11's cause is measured. Rule forever.camera.zoom-ask-fiftieths updated with qafb4.

## Reevaluation before run 4 (session "Shoulder Cam sim: model the tilt following pitch", 2026-12-11)
- Broke: q89ff answered Q10 (turns don't move you) but its pitch numbers can't be fitted, its first-frame metric was wrong, and you moved during it. q21da: a Lua error from the step (a script's name passed for the script). qafb4: the Tele fix's glide wasn't in GetCameraZoom; the replay never played, unlogged. The lesson each time: the step's call path wasn't run offline before queueing (now done for zoomglide: the hold, the asks and the release played on the sim's stand-in).
- Unknown: Q13 below, the one question both the Tele stair and the sim's zoom model hang on.
- Covers: zoomglide answers Q13 by your height with the tilt off (the camera alone), against GetCameraZoom, at a slow and a fast speed. It doesn't reach Q8 (pitch fit) or issue 2: neither is needed for Tele.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q13 | At a slow zoom speed, does the camera glide a zoom ask, with GetCameraZoom showing the goal at once? Or does the camera land it at once too? | forever | open | zoomglide |

Plan tree:
- Camera glides, GetCameraZoom jumps -> the readout is the goal; the Tele fix may work. Fix telezoom to judge by your height, not GetCameraZoom, then rerun it.
- Camera lands at once -> the game ignores cameraZoomSpeed for these asks. Tele's stair is the game's and the speed can't fix it; world.lua lands asks at once too (sim fix), and camall's Tele limit goes to you.
| q2a1d | 2026-12-11 | shoulderpage zoomglide | Q13: the camera LANDS small asks at once. Ten 0.1 asks at speed 0.5 moved GetCameraZoom in one frame each, as at 20; one 1.0 ask at 0.5 glided (142 frames, 90% by 1.29 s). GetCameraZoom follows the camera, not the goal (rule forever.camera.small-zoom-lands-at-once). | Where gliding starts (0.1-1.0), an ask landing mid-glide: not measured. |

### After q2a1d (2026-12-11)
- Q13 -> the plan tree's second branch. Tele's stair is the game's: it lands each small ask at once, and cameraZoomSpeed can't smooth it (why the qafb4 try did nothing).
- The sim fixed: world.lua lands an ask of 0.1 or less at once (W.SNAP_ASK), bigger ones glide. build_sim.py: zero fails. camall's Tele "during" now passes, but only because the tilt-off run is as rough (34.3 px/s vs 29.3 with the tilt): with the tilt off, our steered zoom asks ~0.1 every 0.1 s, which now lands at once too, a ~10 Hz stair the old model glided over. camera-sim forever all: the same 2 of 45 fails as before.
- New, from the model only (not seen in game): every steered zoom of ours (CameraScripts, QuestCam), tilt on or off, is a stair at its asking rate. Whether players see it, and the size where the game starts gliding (bigger asks could glide), are the open questions for a smoother zoom.

### Questions (run 5: shoulderpage zoomsize)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q14 | From what ask size does the camera glide at speed 0.5 (0.12-0.7) and at 2 (0.2-2.0)? By size, or by the time the speed would take? | forever | open | zoomsize |
| Q15 | A 0.1 ask made mid-glide: lands at once, or joins the glide? | forever | open | zoomsize |

Plan tree: a size (or time) where gliding starts -> world.lua's W.SNAP_ASK from it, rerun the sims; a steered zoom asked at or past it each time could glide (a smoother zoom: its own fix card, not this session's). The mid-glide answer goes into world.lua the same way. Dry-run on the stand-in first: the step's sums read both kinds right.
| qf433 | 2026-12-11 | shoulderpage zoomsize | Q14: no size or speed limit. At 0.5, every ask from 0.12 to 1.0 landed in one frame (the 1.0 twice, though q2a1d's 1.0 at 0.5 glided); at 2, 0.2 / 0.5 / 2.0 at once and 1.0 glided (90% by 0.45 s). Q15: the 0.1 sent 0.5 s after a 1.0 landed at once, but that 1.0 had landed at once too, so there was no glide to join. | What makes a big ask glide: NOT KNOWN. Neither run logged the speed read back each frame or what else differed. |

### After qf433 (2026-12-11)
- What holds across qafb4, q2a1d and qf433: every ask of 0.1 or less lands at once. world.lua keeps W.SNAP_ASK 0.1; bigger asks glide there, which the game does only sometimes (2 of 13). The sims weren't rerun: nothing in world.lua's behavior changed (comment only).
- So a smoother steered zoom can't come from bigger asks until we know what makes the game glide one. A next probe would repeat the same ask (1.0 at 0.5, in) several times with the speed read back each frame and the time since it was set, to find what differs between a glide and a jump.
