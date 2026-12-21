# Post-mortem: Support: 5x zoom speed feels like 1x
Date: 2026-12-20. Runs: 6 (budget 3), 2 wasted. Ledger: Tools/tests/wheel-zoom-speed.md

## Runs (from the queue's history)
  run 1 qbc91 shoulderpage longzoom | why new-question | answers: with DynamicCam on: Wheel Zoom armed or not (zoomBypass), and how fast 5 quick notches of 3 arrive on its Reactive Zoom | forever DONE pass=1 fail=0 skip=0  WASTED (setup)
  run 2 q1e7e wheelzoomdc  | why setup | answers: with DynamicCam on: Wheel Zoom armed or not, ns.zoomBypass, how fast 5 quick notches arrive | forever DONE pass=1 fail=0 skip=0
  run 3 q6e01 wheelzoomdc asidenote | why next-build | answers: the DynamicCam note shows on the Wheel Zoom tab, the five settings are greyed, nothing overlaps, shot | forever DONE pass=4 fail=0 skip=0
  run 4 q3276 wheelzonearm full | why new-question | answers: which states leave Camera speed 5 unarmed: switch off, tab off, notice unanswered, your Show in rule here; and what the wheel key is in each | retail DONE pass=2 fail=0 skip=0
  run 5 qde3b shoulderpage notchspeed | why new-question | answers: does Camera speed 5 change anything on 1 yard and 3 yard notches, a steady scroll and a flick, against the game's own scroll | forever DONE pass=1 fail=1 skip=0  WASTED (test-bug)
  run 6 qa52a shoulderpage notchspeed | why test-bug | answers: why Wheel Zoom does not arm on Forever, and Camera speed 1 against 5 on 1 and 3 yard notches | forever DONE pass=1 fail=1 skip=0

## What went wrong
- qbc91: DynamicCam was not loaded; the test only said "needs DynamicCam ON" in words.
- qde3b: Wheel Zoom was unarmed, so all nine scrolls were the game's own. The step failed one verdict, logged no reason and traced anyway.
- Not counted as wasted, but it was: qd322 on Forever was unarmed too (logged "armed false", no verdict), and its 0.38 s went into an engine rule and was reported as ours.

## What would have caught it before the run
Reading ns.Setting's OutsideBlocked against the kit's CineMode off, and the saved outsideCineCameras = false. A verdict on the armed state in longzoom, with the reason logged.

## Changes made because of it
- `.claude/skills/test/SKILL.md` section 2, "Cinematic's own state": set the Allow outside CineMode ticks and check the feature is armed.
- `Dev/ShoulderCamTest.lua` steps longzoom and notchspeed set outsideCineCameras and outsideCineShoulder; notchspeed logs why it is unarmed; armstates covers the CineMode hold (not run).
- DynamicCam tests use `addons = { "DynamicCam" }` (commit f88b4238).
- Engine rules in `Tools/engine/rules/camera-movement.lua`: the wrong Forever figure corrected.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
