# Post-mortem: Support: scroll zoom speed off on mount
Date: 2026-12-22. Runs: 7 (budget 3), 3 wasted. Ledger: Tools/tests/wheel-zoom-speed.md

## Runs (from the queue's history)
  run 1 q876d shoulderpage wheelpause | why first | answers: Does Wheel Zoom and Camera speed go off when the Shoulder Cam is paused by its row (as a mount does under the old rule)? Does a 1.2 Camera speed work, and what step does the slider have? | forever DONE pass=1 fail=5 skip=0  WASTED (test-bug)
  run 2 q9a81 shoulderpage wheelpause | why test-bug | answers: Why is Wheel Zoom off with nothing paused; does the 0.1 step slider read 1.2x | forever DONE pass=2 fail=4 skip=0
  run 3 qa990 shoulderpage wheelpause | why new-question | answers: Is Wheel Zoom never set by ApplyShoulderCam on Forever, or set then taken back | forever DONE pass=2 fail=4 skip=0  WASTED (test-bug)
  run 4 q6e24 shoulderpage wheelpause | why test-bug | answers: With CineMode on and the Shoulder Cam really on: is Wheel Zoom and Camera speed 1.2 kept while the row pauses it | forever DONE pass=3 fail=3 skip=0  WASTED (test-bug)
  run 5 qfc51 shoulderpage wheelpause | why test-bug | answers: After the fix: Wheel Zoom and Camera speed 1.2 kept while paused, not paused too | forever DONE pass=6 fail=0 skip=0
  run 6 qcbfe shoulderpage controlsalone controlsmenu | why new-question | answers: Do Wheel Zoom, Mouse Look and Turning run with the Shoulder Cam off (CineMode on)? Does Glide work with it off? Do General's Quick Cams and Controls bands and the Controls page show right, and does a Controls row open its tab? | forever DONE pass=12 fail=1 skip=0
  run 7 q3d29 shoulderpage controlsalone turningnotice controlsmenu | why new-question | answers: Does Turning on its own ask the notice once, Cancel turn the tab off, Accept start the turn? Does controlsalone pass now? Do the Controls icons show? | forever DONE pass=19 fail=0 skip=0

## What went wrong
- Runs 1, 2, 3 (q876d, q9a81, qa990): the kit leaves CineMode off, so the Shoulder Cam read as not applied and ApplyShoulderCam took Wheel Zoom off. All three failed "Wheel Zoom is on" before the pause was even tested; run 1 also expected the new 0.1 step on the old build, which was meant. Run 2 added a "why" line and run 3 a second probe, and neither found the cause.
- Run 4 (q6e24): with CineMode on, "not paused" passed, but the Camera speed rate read 4 against the expected 1.2. The test had left the Action card's speed on: wheelZoomAction was not set false.
- Runs 5, 6, 7 were new questions or the fix itself: run 5 passed, run 6 (qcbfe) had one test-bug fail (offset read before the give-back), run 7 passed 19 of 19.

## What would have caught it before the run
- Runs 1 to 3: a step that tests a Shoulder Cam feature must check its own start first. The first line of its log (shoulder true applied true) showed applied true, and the failing "why" line said shoulderCam true, but nothing asked ns.IsCineModeOn() before the verdicts. A preflight line "the Shoulder Cam is applied (CineMode on), else stop" would have ended run 1 with one clear line.
- Run 4: the step set every setting it checks except the Action card (the test comment says the rate read 4, the Action card's speed). Reading the Core.lua zoom rate for wheelZoomAction before queueing would have shown it.
- Run 6's offset fail: the baseline was read before the give-back, a thing the offline matrix could not show but the step's own comment could have checked.

## Changes made because of it
- Dev/ShoulderCamTest.lua:11547 wheelpause now turns CineMode on itself and logs it (and :11563 sets wheelZoomAction false), so the step starts in the player's state.
- Dev/ShoulderCamTest.lua controlsalone: the offset verdict reads the game's own 0 after the give-back, not the earlier 1.60.
- Not made: a kit-wide check that fails a Shoulder Cam step when the Shoulder Cam is not applied. It would need a flag on each test saying it wants the Shoulder Cam, in Dev/TestKit.lua; not decided yet.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
