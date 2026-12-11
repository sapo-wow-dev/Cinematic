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
