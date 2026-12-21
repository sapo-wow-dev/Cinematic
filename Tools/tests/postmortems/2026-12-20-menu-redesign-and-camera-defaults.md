# Post-mortem: Menu redesign and camera defaults
Date: 2026-12-20. Runs: 8 (budget 3), 1 wasted. Ledger: Tools/tests/quick-cams.md

## Runs (from the queue's history)
  run 1 q8449 quickcams wheel layout spots page drag | why first | answers: Q16 new page draws, Q17 dragged icon lands on the bar, Q18 removed cam leaves a gap | forever DONE pass=12 fail=1 skip=0  WASTED (test-bug)
  run 2 qc2df quickcams spots page | why test-bug | answers: empty spots are rings, wheel circle smooth, page never scrolls, removed cam leaves 6 icons | forever DONE pass=14 fail=0 skip=0
  run 3 q42c3 quickcams flyby stop | why new-question | answers: Q19 Q20: does a fly-by from a sleeping camera turn, and does the new Stop work | forever DONE pass=6 fail=0 skip=0
  run 4 q7e99 quickcams portrait stop layout | a new ask (Portrait, Stop button) | forever DONE pass=7 fail=0 skip=0
  run 5 q0eae quickcams portrait | fix: run 4's shot showed the hat hiding the face | forever DONE pass=1 fail=0 skip=0

  run 6 q9012 quickcams moves over layout | a new ask (every cam ends by itself) | forever DONE pass=10 fail=5 skip=0
  run 7 q0d6a quickcams moves zoom | does a one-ask zoom land | forever DONE pass=15 fail=0 skip=0
  run 8 qd722 quickcams moves run | shortened cams, zooms while running | forever DONE pass=26 fail=2 skip=0 (Hero 0.9 s over)

## What went wrong
- Run 6: the zoom ended far off (first person, or 39 yd for 6). Earlier runs judged only the zoom a move ended on,
  and the user stood still. Run 7 passed, but its steered zooms landed too: cause not reproduced, the character was
  running in run 6.
- Run 4: Portrait's first framing looked down from above. Its verdict (played, ended, zoom back) passed; only the shot
  showed it. Hero and the tele shots already tilted the camera; Portrait was built without one.
- Run 1: the spots step counted `{ face and face:GetChildren() }`, which keeps only the first child, so it failed with
  "1 icons on the wheel" while the shot showed the gap drawn right.
- Outside the runs: q646d's "Fly-by is turning" passed on the fly-by's own flag while the camera never moved (asleep
  orbit). The user found it, not the test.

## What would have caught it before the run
- Run 1: running the step's body against the offline stand-in (Tools/offline/quickcams.lua checks the addon, not the
  test's own counting).
- Fly-by: a verdict on what the game was sent (the yaw axis and turn speed), from a sleeping orbit.

## Changes made because of it
- Dev/QuickCamsTest.lua:231 counts `face and { face:GetChildren() } or {}`.
- Dev/QuickCamsTest.lua:79 new step "flyby": starts from a sleeping orbit and passes only with the camera turning.
- Tools/offline/quickcams.lua: "Fly-by wakes the orbit".
- No kit or preflight change: catching run 1 offline needs a preflight that runs kit step bodies against the
  stand-ins, which doesn't exist yet.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
