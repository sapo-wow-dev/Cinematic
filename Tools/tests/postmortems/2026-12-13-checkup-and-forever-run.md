# Post-mortem: Checkup and Forever run
Date: 2026-12-13. Runs: 8 (budget 3), 3 wasted. Ledger: Tools/tests/follow-hud.md, Tools/tests/player-frame-fade.md, Tools/tests/welcome-window.md

## Runs (from the queue's history)
  run 1 q3d97 welcomewin oldcopy | why first | answers: welcome-window Q33, Q34: the two Cinematic layout fixes on the real game's layouts | forever DONE pass=13 fail=1 skip=0
  run 2 q71b4 hrtest powerbars | why next-build | answers: player-frame-fade Q13: the power bar fix in a real fight | forever DONE pass=4 fail=0 skip=0
  run 3 q6215 followtest relaid | why new-question | answers: Q22 does the game lay its stack out after our loop and does the fix keep every frame over; Q23 is that the flicker you saw | forever DONE pass=3 fail=0 skip=0  WASTED (test-bug)
  run 4 q9ecf followtest relaid | why test-bug | answers: Q22 does the game lay its stack out after our loop and does the fix hold; Q23 is that the flicker you saw, or a stop or alpha flipping; who asks for the extra layouts | forever DONE pass=5 fail=0 skip=0
  run 5 q1320 followtest dips | why next-build | answers: Q23 the followed frames keep their height as the game lays its stack out again | forever DONE pass=3 fail=0 skip=0  WASTED (setup)
  run 6 q538c followtest dips | why setup | answers: Q23 the followed frames keep their height as the game lays its stack out again, a drop on them | forever DONE pass=2 fail=1 skip=0  WASTED (test-bug)
  run 7 q76ea followtest dips | why test-bug | answers: Q23 stacked frames drawn off their place for a frame, our loop awake or asleep; does looking at once cure it | forever DONE pass=3 fail=1 skip=0
  run 8 q6f30 followtest dips | why next-build | answers: Q23 the built fix: no stacked frame drawn off its place, our loop asleep or awake | forever DONE pass=4 fail=0 skip=0

## What went wrong
- q6215: counted the game's moves by a SetPoint argument it never passes: 0 seen, read as "none".
- q1320: the fault needs a drop on the frames; the layout there had none, so it passed for nothing. It also asked the user to turn on a Shoulder Cam that was still sliding over.
- q538c: read the frames' places in an OnUpdate, between the game's move and ours in the same frame: its fail could have been nothing.
- q9ecf's "0 drawn at home" was taken for every state; whether our loop slept wasn't logged, so the flicker the user named first was missed for three runs.

## What would have caught it before the run
Each step run offline on the code before the fix: q6215's and q1320's would have passed there too. The known rule all.frame.in-frame-order (newest frame first) says where a look in an OnUpdate falls. Reading drive.Rouse: a loop that hides its frame at rest is a state of its own.

## Changes made because of it
- Dev/FollowHudTest.lua:934: step dips sets up its own drop and FAILs without one (:282: Slid waits 8 s before it asks).
- Dev/FollowHudTest.lua:867: places read as drawn, by a timer at the next frame's start; our loop asleep and awake told apart and counted.
- Tools/offline/followhudsteps.lua:325: each verdict shown to fail on its own planted fault; the step also run on the code before the fix.
- Tools/offline/shoulderdrivematrix.lua, stack-laid: the sleeping loop on the bench, so this fault shows offline.
- Tools/engine/rules/ui-frames.lua:1524: a frame shown from a hook in the game's update runs a frame late.
- Not made: reading places as drawn, in the kit for every test (now in this one step only).

## Cause
cause: test-bug
