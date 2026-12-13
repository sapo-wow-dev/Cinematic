# Post-mortem: Support: Player Frame snaps off at full health
Date: 2026-12-13. Runs: 5 (budget 3), 2 wasted. Ledger: Tools/tests/player-frame-fade.md

## Runs (from the queue's history)
  run 1 q3697 hrtest 5 6 7 | why first | answers: Q3-Q5 a status bar keeps a secret between two secrets and gives the right alpha, Q6 the game's own easing, Q7 the real player frame fades by it, Q8 real health events drive it, Q9 cost | forever DONE pass=10 fail=0 skip=1  WASTED (test-bug)
  run 2 q6834 hrtest 7 | why test-bug | answers: Q8 real health drives the fade: up after a fight while hurt, out at full; mouseover at its normal speed | forever DONE pass=1 fail=0 skip=0
  run 3 q41dc hrtest 7 | why next-build | answers: Q11: the timed fade on EllesmereUI's real player frame, which flickered from a secret alpha on 2026-11-16 | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 4 q13c2 hrtest 8 9 10 11 | why test-bug | answers: Q11: no flicker and a smooth fade out on EllesmereUI's real player frame | forever DONE pass=3 fail=0 skip=0
  run 5 q21a5 hrtest 12 13 | why new-question | answers: Q12: the first fall after a /reload opens the Calm Timer and shows your health bar | forever DONE pass=2 fail=0 skip=0

## What went wrong
- Run 1: step 7 asked for armor off and on to lose health; it stayed full, so nothing showed. Step 6's 6 s Fade in time was still set in step 7, so mouseover looked broken.
- Run 3: meant for EllesmereUI's frame, but a --needs note was all that asked for the addon. It wasn't loaded; the step took the game's frame and passed.

## What would have caught it before the run
- Run 1: an offline run of the steps in order, checking the settings each leaves behind.
- Run 3: the log's own addons line; a step naming the frame it must test.
- The dips on frames followed every frame: the 2026-11-16 flicker fix, read before building (secretease.lua own finds them).

## Changes made because of it
- Dev/ThresholdTest.lua:434 RealStep takes the frame wanted and fails before asking for anything when another is drawn.
- Dev/ThresholdTest.lua:483 EuiSolo: the test loads the addon and puts the list back.
- Step 6 puts its fade times back itself; step 7 asks for a real hit.
- Tools/offline/secretease.lua "own" (frames as EllesmereUI's) and Tools/offline/fallafterreload.lua.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
