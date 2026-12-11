# Post-mortem: Vertical offset smoothing on cam start
Date: 2026-12-10. Runs: 5 (budget 3), 2 wasted. Ledger: Tools/tests/shoulder-tilt-camera-ease.md

## Runs (from the queue's history)
  run 1 q5c34 shoulderpage camera | why first | answers: Does the tilt now ease out with the side offset when the idle camera starts (pad rising in steps, no cut), and does it look smooth to you? | forever DONE pass=3 fail=3 skip=0  WASTED (test-bug)
  run 2 qe773 shoulderpage camera | why test-bug | answers: Do the step's own checks now pass with the tilt easing out under the idle camera? | forever DONE pass=4 fail=2 skip=0  WASTED (test-bug)
  run 3 qbef3 shoulderpage camera | why test-bug | answers: Do all the camera step's checks pass, and with Show again can you watch it smooth? | forever DONE pass=10 fail=0 skip=1
  run 4 qc39d shoulderpage camera | why next-build | answers: Is the idle camera's start smooth now with thousandth pad writes, and does the game keep thousandths? | forever DONE pass=6 fail=1 skip=0
  run 5 q942a shoulderpage camera | why missed-state | answers: What moves in one frame as the idle camera starts (pad, offset or zoom), the jump you saw in qc39d? | forever DONE pass=6 fail=1 skip=0

## What went wrong
- q5c34 (wasted): the fix worked and the user saw it smooth, but 3 of the camera step's own checks were wrong.
  A fixed 3 s wait caught the way in unfinished (pad 0.54). A 3-step count was too high for the idle camera's
  slow ease (offset 87% in 1.5 s after it starts). And the way back expected the tilt-off pad, which is only
  true after a cut, the old behavior this change removed.
- qe773 (wasted): still a test bug. The way back's "only falling" check had no room for the pad's own step as
  the zoom comes back (0.23, 0.24, then down). The user also missed the movement ("Didn't see").
- qbef3: every check passed, but the user saw a stutter ("small steps"). No check measured the gaps between
  writes: the pad moved in hundredths, a new one only every 0.3-0.6 s on that slow ease, each a ~0.3 s glide
  of the game's. This was predictable from the engine rules before any run.
- qc39d: the stutter fix (thousandths) worked in the log, but the user saw "jumped as it started". The log
  only kept every Nth frame and no zoom, so it couldn't say what jumped.
- q942a: a probe for qc39d. Nothing we write jumped (pad 0.007, offset 0.02, zoom 0 in the biggest frame).
  The jump is still unexplained; the camera's own opening isn't measured.

## What would have caught it before the run
- q5c34, qe773: checking the step's new expectations against the run logs already on disk before queuing
  (the rule "replay recordings before a rerun"). Each wrong check was visible in q5c34's own rows; qe773's
  was in qe773's rows, which the next run's checks were not compared against.
- qbef3: arithmetic from engine rule forever.dynamicpitch.write-glide and the q5c34 rows (pad 0.20, 0.20,
  0.21... every 0.3-0.6 s). The shoulder sim could have shown it, but it doesn't model the tilt.
- qc39d, q942a: a sim that models the tilt and plays the real idle camera, which neither sim does. The
  user asked "are we not using the cam simulator?" after run 5: the sims were never tried for this.

## Changes made because of it
- Camera/ShoulderCam.lua:868 the pad written in thousandths (the stutter's cause), pinned offline by
  Tools/offline/shoulderheight.lua:147 (every write a new pad while easing, no stalls).
- Dev/ShoulderCamTest.lua:10536 waits till the way in is done instead of a fixed 3 s; :10646 allows the
  pad's hundredth step on the way back; :10625 checks the game keeps thousandths.
- Dev/ShoulderCamTest.lua:10520 and :10659 Show again: the user can watch the movement again (up to 5
  times) instead of "Didn't see" wasting the answer.
- Dev/ShoulderCamTest.lua:10184 Biggest: every frame's largest change of pad, offset and zoom at a
  camera's start and end, not only Shown's sample, so a one-frame jump can't hide between samples.
- Session "Shoulder sim: model the tilt and real camera openings" (local_4dea19f6) adds the tilt (glide,
  pad curve, zoom snap) to Tools/shoulder-sim/sim.lua, plays the real idle camera, and flags stutters and
  jumps, calibrated against q5c34/qbef3 (stutter) and qc39d/q942a. In progress.
- Not made: a queue check that the new checks pass on the last log's rows before an add (a "--replay"
  of the step's verdicts over the recorded rows). It needs the steps' checks split from their recording;
  for /test-retro.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
