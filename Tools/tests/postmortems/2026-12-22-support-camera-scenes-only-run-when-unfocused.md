# Post-mortem: Support: camera scenes only run when unfocused
Date: 2026-12-22. Runs: 4 (budget 3), 2 wasted. Ledger: Tools/tests/camera-input-log.md

## Runs (from the queue's history)
  run 1 qc068 camerainputlog  | why first | answers: the user says the Log button / camera input lines / scene-end cause are not working: which of the three, and why (new code loaded? script ended? lines made?) | forever DONE pass=10 fail=1 skip=0  WASTED (test-bug)
  run 2 qdc33 camerainputlog  | why test-bug | answers: does a camera script ended by your camera input log '(camera) - last input: ...' in /cine log (the one check qc068 could not make) | forever DONE pass=10 fail=1 skip=0  WASTED (test-bug)
  run 3 q02e6 camerainputlog  | why test-bug | answers: does a camera script ended by your camera input log '(camera) - last input: ...' in /cine log (qc068 and qdc33 could not make this check) | forever DONE pass=11 fail=0 skip=0
  run 4 q3acd camerainputlog  | why new-question | answers: Q4: does the Log list You started/stopped moving and You left the ground / You landed | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Run 1 qc068 (script test): the step played a camera script while the user was still walking, so its Walk rule ended it
  "(walk)" before the hold; the one check it existed for (the scene-end line names the input) could not be made.
- Run 2 qdc33: stood still this time, but the script's 30 s ran out ("done") while the user took 32 s to press the button.
- Both were my test's setup, not the code: the code under test passed from run 1 on (Log button, Log lines, new code loaded).
- Not known: why the user saw the Log button and lines "not working" before run 1; run 1 found all of it working in game.

## What would have caught it before the run
- Reading the script's own end rules before playing it (CameraScripts.lua: the Walk rule, a step's seconds): a script that
  ends by itself or by walking cannot wait on a person. A step that hands a script to a person needs it unable to end any
  other way, and the wait should log what ended it.
- The earlier kit test of Quick Cams (Dev/QuickCamsTest.lua) already played scripts hands off; none waited on a person.

## Changes made because of it
- Dev/TestSteps.lua:125 Steps.InputScript(r, name): waits till you stand still, then plays a 300 s zoom script with Walk
  ignored, so only your camera input can end it. Pinned offline in Tools/offline/teststeps.lua (the InputScript block: it
  waits while you walk, ignores Walk, is long enough). Dev/CameraInputLogTest.lua step 3 takes it by name instead of its
  own copy.
- Dev/CameraInputLogTest.lua steps 1-2 marked proven (q02e6); step 3 lost its mark when it took the library script, so the next run covers it.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
