# Post-mortem: Support: enemy names missing at range
Date: 2026-12-21. Runs: 6 (budget 3), 1 wasted. Ledger: Tools/tests/name-distance-gap.md

## Runs (from the queue's history)
  run 1 q466f namegap  | why first | answers: Q2-Q4: hidden within 28 yd by the dim check, any other gap, where plates and names start | forever DONE pass=1 fail=0 skip=0
  run 2 qf262 namegap  | why new-question | answers: Q5: CineMode leaves no setting naming far enemies; Q2, Q3: any gap on the walk in | forever DONE pass=0 fail=2 skip=0
  run 3 q58fa namegap  | why next-build | answers: Do far enemy names stay with CineMode on, and do names stay up on the walk in? | forever DONE pass=2 fail=0 skip=0
  run 4 qa865 namegap odd wall choices | why new-question | answers: Q6 odd fades in view and behind walls, Q7 the planned threshold, Q8 each NPC Names choice, Q9 yellow mobs far off | forever DONE pass=2 fail=1 skip=0  WASTED (test-bug)
  run 5 qc2c0 namegap odd wall | why test-bug | answers: Q6 odd fades in view and behind walls, Q7 the planned threshold | forever DONE pass=1 fail=1 skip=0
  run 6 q63c3 namegap odd wall | why next-build | answers: Q6/Q7 in game: the corrected rule names every mob in view and hides walls where it can tell | forever DONE pass=2 fail=0 skip=0

## What went wrong
- Run 4 (qa865) wasted: the test didn't tick the hostile NPC name row itself (the walk had passed on a tick left by an earlier step), and its wait ended while the user was still running.
- Runs 5 and 6: the first fix hid under the wall fade's value, so names in view were lost at wall fade 1 or min alpha 0.3. The walk tried only the game's defaults.

## What would have caught it before the run
- Run 4: running the step offline with the rows off and a moving player.
- Runs 5 and 6: an offline table of fade settings against the rule, written with the first fix.

## Changes made because of it
- Dev/NameGapTest.lua:86 NamesAloneUp ticks both NPC name rows itself.
- Dev/NameGapTest.lua:125 WaitNear waits until the player stands still with a mob near.
- Tools/offline/farenemynames.lua: readings from the game under each odd fade setting, shown or hidden.
- Tools/engine/rules/nameplates-units.lua: forever.plate.alpha-cvars-ignored (others' alpha replaces; wall dim multiplies distance fade).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
