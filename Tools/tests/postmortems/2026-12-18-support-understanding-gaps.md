# Post-mortem: Support understanding gaps
Date: 2026-12-18. Runs: 5 (budget 3), 2 wasted. Ledger: Tools/tests/wheel-zoom-speed.md

## Runs (from the queue's history)
  run 1 q3c31 shoulderpage wheelspeed | why first | answers: B89 player: does Wheel Zoom ever make zoom faster than the game's own; does cameraDistanceRateMult 3 speed our glide; do rules getcamerazoom-is-end and small-zoom-lands-at-once agree for wheel-sized asks | forever CUT-OFF  WASTED (cut-off)
  run 2 q0612 shoulderpage wheelspeed | why user-redo | answers: B89 player: does Wheel Zoom ever make zoom faster than the game's own; does cameraDistanceRateMult 3 speed our glide; do rules getcamerazoom-is-end and small-zoom-lands-at-once agree for wheel-sized asks | forever DONE pass=1 fail=0 skip=0
  run 3 qbb01 shoulderpage movespeed | why new-question | answers: B89: does a MoveViewOutStart zoom arrive sooner than CameraZoomOut (bubble); does cameraDistanceRateMult 3 or cameraZoomSpeed 50 speed the camera; is GetCameraZoom the camera when MoveView drives it | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 4 qa299 shoulderpage movespeed | why test-bug | answers: B89: does a MoveViewOutStart zoom arrive sooner than CameraZoomOut (bubble); does it land on the asked 2 yd; does cameraZoomSpeed 50 speed the camera; is GetCameraZoom the camera when MoveView drives it | forever DONE pass=1 fail=0 skip=0
  run 5 qb3e1 shoulderpage wheeltab | why next-build | answers: Does the real game set cameraDistanceRateMult to 3 as a notch glides and put the player's 1 back about 1.3 s after, with nothing left held; is the new slider on the tab with nothing over it | forever DONE pass=17 fail=0 skip=0

## What went wrong
- Run 1 (q3c31): a /reload came in mid-test, no log saved, nothing measured. Not our code; re-queued as the user asked.
- Run 3 (qbb01): the movespeed test stopped a MoveViewOutStart zoom with MoveViewOutStop alone. That doesn't stop it: the camera ran to the farthest zoom (+9). The test had no check for a runaway, so every trace after it ran too.
- Run 4 (qa299): re-run with DynamicCam's full stop sequence. It still ran away in 9 of 11 traces, so the run answered "MoveViewOutStart does not stop where asked here" but not why. Not wasted by a bug, but it spent a run on a line we then dropped.

## What would have caught it before the run
- Run 3: DynamicCam's own stop sequence (MouseZoom.lua and LibCamera.lua, read-only) was in reach before the test was written; reading it first gives the right Halt() the first time.
- Both: a probe of an API that keeps moving the camera needs a runaway check in its first trace, so the rest do not run on.<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->

## Changes made because of it
- Dev/ShoulderCamTest.lua, movespeed step (the Trace helper, about lines 11662-11712): a MoveView trace that moves more than 3 yards (the most any trace asks) sets `runaway`, logs "MOVE runaway", and the other MoveView traces are skipped and logged; the step's pass check accepts that (line 11772). The next run of a probe like this stops after one bad trace, not nine.
- Tools/engine/rules/camera-movement.lua: rule forever.zoom.rate-mult-halves-camera-arrival records that MoveViewOutStart did not stop at the asked yards (9 of 11 traces), so a later run starts from that.<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
