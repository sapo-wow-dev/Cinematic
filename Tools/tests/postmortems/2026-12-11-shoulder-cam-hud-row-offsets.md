# Post-mortem: Shoulder cam HUD row offsets
Date: 2026-12-11. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/shoulder-follow-hud-rows.md

## Runs (from the queue's history)
  run 1 qbff4 shoulderpage ownplace | why first | answers: In game: does a row's own Left/right/Up/down move only its frame (cast bar, PRD) from its own place whatever hangs on what on Forever; does Left/right flip on the left shoulder; are the two sliders side by side with nothing over them | forever DONE pass=6 fail=0 skip=0
  run 2 qcba4 shoulderpage ownplace follow page | why next-build | answers: All frames Left/right moves every frame once (cast bar hung on the PRD not twice); the table's sliders line up; Follow strength shown on Calibrate and Lowest point under Vertical offset with nothing over them; the Shoulder Cam tab's offsets and little screen still clear | forever DONE pass=18 fail=3 skip=0
  run 3 q8ec9 shoulderpage ownplace | why next-build | answers: Do the row and All frames sliders move their frames at once on the right shoulder (qcba4: r:Set while settled moved nothing in 4 s); why the resting driver missed r:Set in game (DRIVE lines: asleep, dueAt, steady, zoomSame, padOn) | forever DONE pass=9 fail=1 skip=0  WASTED (test-bug)
  run 4 q16a4 shoulderpage ownplace | why test-bug | answers: Does Left/right +100 sit 100 to the left on the left shoulder when changed through the slider | forever DONE pass=10 fail=0 skip=0

## What went wrong
- Run 2 (avoidable): ownplace changed the rows' values with r:Set, which wakes nothing; the
  driver was resting and in game took up none of it in 4 s. A real bug too: the sliders
  themselves woke nothing either, so a player's drag waited for the driver's next look.
- Run 3 (wasted): the fix moved ownplace's right-shoulder changes to the real sliders but
  left the left shoulder's last change on r:Set; it hit the same no-wake path.

## What would have caught it before the run
- Run 2: Tools/offline/shoulderdrivematrix.lua had no "a setting changed while resting"
  cell; one would have shown the change waiting for the next rest look rather than
  moving on the next frame, and the sliders needing a wake.
- Run 3: grepping the step for every r:Set of a key the follower reads after the fix,
  not only the ones that failed.

## Changes made because of it
- Tools/offline/shoulderdrivematrix.lua:223-229, :303-308: "setting" (no wake) and
  "slider" (ns.ShoulderFollowWake) cells, pinned: the slider moves the cast bar on the
  next frame.
- Camera/ShoulderCam.lua:5190 ns.ShoulderFollowWake, called by every Follow HUD slider,
  Lowest point and Follow strength.
- Dev/ShoulderCamTest.lua:11609 Drive (the driver's rest state, DRIVE lines) and :11620
  Slide (changes go through the tab's real sliders); every ownplace change uses Slide.
- Not made: a kit-wide check that r:Set on a follower key wakes it. r:Set is generic and
  r:Set-then-measure is fine for settings read every frame; it would need a per-feature
  list of resting readers, which the kit doesn't have. Still unknown: why the resting
  driver in game sometimes took up an unwoken change in 0.5 s and sometimes not in 4 s.

## Cause
cause: test-bug
