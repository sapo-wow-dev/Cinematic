# Post-mortem: Support: 5x zoom speed feels like 1x
Date: 2026-12-21. Runs: 13 (budget 3), 3 wasted. Ledger: Tools/tests/wheel-zoom-speed.md

## Runs (from the queue's history)
  run 1 qbc91 shoulderpage longzoom | why new-question | answers: with DynamicCam on: Wheel Zoom armed or not (zoomBypass), and how fast 5 quick notches of 3 arrive on its Reactive Zoom | forever DONE pass=1 fail=0 skip=0  WASTED (setup)
  run 2 q1e7e wheelzoomdc  | why setup | answers: with DynamicCam on: Wheel Zoom armed or not, ns.zoomBypass, how fast 5 quick notches arrive | forever DONE pass=1 fail=0 skip=0
  run 3 q6e01 wheelzoomdc asidenote | why next-build | answers: the DynamicCam note shows on the Wheel Zoom tab, the five settings are greyed, nothing overlaps, shot | forever DONE pass=4 fail=0 skip=0
  run 4 q3276 wheelzonearm full | why new-question | answers: which states leave Camera speed 5 unarmed: switch off, tab off, notice unanswered, your Show in rule here; and what the wheel key is in each | retail DONE pass=2 fail=0 skip=0
  run 5 qde3b shoulderpage notchspeed | why new-question | answers: does Camera speed 5 change anything on 1 yard and 3 yard notches, a steady scroll and a flick, against the game's own scroll | forever DONE pass=1 fail=1 skip=0  WASTED (test-bug)
  run 6 qa52a shoulderpage notchspeed | why test-bug | answers: why Wheel Zoom does not arm on Forever, and Camera speed 1 against 5 on 1 and 3 yard notches | forever DONE pass=1 fail=1 skip=0
  run 7 q32fc shoulderpage notchspeed | why next-build | answers: does the new Camera speed 5 take a 3 notch flick much farther and as fast in game | forever STOPPED pass=1 fail=0 skip=0  WASTED (stopped)
  run 8 qadc6 shoulderpage notchspeed | why user-redo | answers: does the new Camera speed 5 take a 3 notch flick much farther and as fast in game | forever DONE pass=2 fail=0 skip=0
  run 9 qa4dd shoulderpage dollyarm | why new-question | answers: what, called just before the drive, makes GetCameraZoom follow MoveView every time, out and in | forever DONE pass=1 fail=0 skip=0
  run 10 qa7bf shoulderpage dollyfloor | why new-question | answers: is 0.76 the dolly's doing or the game's closest third person, and which settle gets on into first person | forever DONE pass=1 fail=0 skip=0
  run 11 q8c9c shoulderpage dollystuck | why new-question | answers: why a real notch stops at 0.76, with the Shoulder Cam offset on and off, and which ask gets on in | forever DONE pass=1 fail=0 skip=0
  run 12 q7159 shoulderpage dollywheel | why next-build | answers: does the second look reach first person, and do the other cases still pass | forever DONE pass=12 fail=0 skip=0
  run 13 qd65b shoulderpage dollywheel | why next-build | answers: are Glide Off notches driven and do they land and stop, on Forever | forever DONE pass=14 fail=0 skip=0

## What went wrong
- Runs 1 and 5: Wheel Zoom was not armed on Forever (Cameras held to CineMode, the kit turns CineMode off), so the game's own scroll was timed and read as ours.
- Run 7: stopped part way.
- Not a run, the worst miss: after the dolly passed, the user judged it with Glide Off saved, which skipped it. They had never seen it.
- The player's video was read as arrival time and distance, not as how the camera moves, so the first fix made quick scrolls go farther. The user had to say it was a "crazy fast dolly".

## What would have caught it before the run
- A verdict that Wheel Zoom is armed, before any timing.
- Reading the user's saved settings before asking them to judge the feel: the test set Glide 0.15 itself.

## Changes made because of it
- Dev/ShoulderCamTest.lua:12206, dollywheel fails at once when Wheel Zoom isn't armed.
- Dev/ShoulderCamTest.lua:12262, two cases with the user's own Glide Off.
- Core.lua:5259, Camera speed over 1 drives at Glide Off too.
- Memory note read-saved-settings-before-feel.
- Memory note describe-video-motion-first: a video's motion is described next to ours and confirmed before building.

## Cause
cause: setup
