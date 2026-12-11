# Post-mortem: Shoulder Cam sim: model the tilt following pitch
Date: 2026-12-11. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/shoulder-tilt-camera-ease.md

## Runs (from the queue's history)
  run 1 q89ff shoulderpage tiltpitch | why first | answers: Q7-Q10 of Tools/tests/shoulder-tilt-camera-ease.md: is qdaeb's first-frame jump real, how the tilt's move with pitch scales with angle/pad/zoom, whether eased or restarted starts and a turn jump too (issue 2's candidate) | forever DONE pass=1 fail=0 skip=0
  run 2 q21da shoulderpage telezoom | why next-build | answers: Q11-Q12 of Tools/tests/shoulder-tilt-camera-ease.md: does the Tele zoom glide through the fiftieth asks in game, smooth by eye | forever STOPPED pass=0 fail=1 skip=0  WASTED (stopped)
  run 3 qafb4 shoulderpage telezoom | why test-bug | answers: Q11-Q12 of Tools/tests/shoulder-tilt-camera-ease.md: does the Tele zoom glide through the fiftieth asks in game, smooth by eye | forever DONE pass=0 fail=1 skip=1
  run 4 q2a1d shoulderpage zoomglide | why new-question | answers: Q13 of Tools/tests/shoulder-tilt-camera-ease.md: does the camera glide a zoom ask at a slow speed, or land it at once (camera vs GetCameraZoom readout) | forever DONE pass=1 fail=0 skip=0

## What went wrong
- q21da (wasted): the new telezoom step passed the script's name ("script:tele") to ns.PlayCameraScript, which wants the script; a Lua error before the camera started.
- qafb4 (avoidable as a fix check): it tested a fix whose mechanism (the camera gliding a small ask at cameraZoomSpeed) came from world.lua's stand-in, never measured in game. The game didn't glide; q2a1d then measured why. Its Show again replay also didn't play, and the step didn't log why.
- q89ff (data, not wasted): its "first frame" number compared the call's own frame (+0.000 for all 62), and you moved mid-run with nothing marking which traces.

- qf433 (run 5, not wasted but not conclusive): it swept ask sizes once each and logged only GetCameraZoom. The same ask glided in q2a1d and landed at once here, and nothing logged could say why.

## What would have caught it before the run
- q21da: playing the step's own call on the sim's stand-in (tilt.World + ns.PlayCameraScript) first. Done from qafb4 on: the call played offline, zoom 8 -> 4, before queueing.
- qafb4: asking "has the game ever shown this?" of every model behavior a fix depends on. world.lua's zoom glide for small asks had no rule behind it; a one-step probe (zoomglide) should have come first.
- q89ff: a dry run of the step's sums on recorded samples (qdaeb's frames) would have shown the +0.000.

## Changes made because of it
- Dev/ShoulderCamTest.lua:11166: telezoom gets the script via ns.CameraScriptToPlay("tele"), and its Show again replay zooms back to 8 yd and logs PlayCameraScript's return (the "Show again: played ..." line).
- Dev/ShoulderCamTest.lua:10276: Trace's first-frame jump is the frame after the call (samples[2] - samples[1]).
- Dev/ShoulderCamTest.lua:11091: tiltpitch marks and drops a trace taken while you moved (GetUnitSpeed / IsFalling each 0.05 s).
- Tools/camera-sim/world.lua (ZoomBy, W.SNAP_ASK): small zoom asks land at once, as measured; the comment names the run. Tools/engine/rules/camera-movement.lua: rule forever.camera.small-zoom-lands-at-once, so the next fix built on the zoom can check it.
- Not made (for the next zoom probe): repeat one ask several times and log the speed read back each frame and the time since it was set, so a glide and a jump can be told apart by what differed. Written in the ledger's "After qf433".
- Not made: a general "the model's behavior has a rule" check in the sim (each world.lua behavior tagged with its rule id, untagged ones listed). Needs a pass over world.lua; a sim-improvement job.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug (q21da), game-fact (qafb4: the sim's zoom model was wrong)
