# Post-mortem: Support: click through hidden nameplates
Date: 2026-12-20. Runs: 6 (budget 3), 4 wasted. Ledger: Tools/tests/plate-click.md

## Runs (from the queue's history)
  run 1 qbea9 plateclick full | why first | answers: Q1 can an addon clear a plate's hit points out of combat; Q2 does the game restore them by itself; Q3 does a cleared plate stop taking the mouse (mouseover) while the mob is there; Q4 are friendly city plates already name-only with no hit area | forever DONE pass=4 fail=2 skip=1
  run 2 qa8d7 plateclick full | why next-build | answers: Q3 does a plate hidden by the fade take no mouse; Q5 is it given back, from the start of a fade in and after a reversal; Q6 is everything given back in a fight with nothing blocked | forever DONE pass=7 fail=4 skip=0  WASTED (test-bug)
  run 3 qe0fa plateclick full | why test-bug | answers: Q3 does a plate hidden by the fade take no mouse; Q5 is it given back, from the start of a fade in and after a reversal; Q6 is everything given back in a fight with nothing blocked; Q7 what brought CineMode back 0.2 s into the fade in qa8d7 | forever DONE pass=10 fail=3 skip=0  WASTED (test-bug)
  run 4 q6376 plateclick full | why test-bug | answers: Q3 is it the clearing that hides it, not the camera (give back while hidden); Q5 given back from the start of a fade in and after a reversal; Q6 every plate given back in a fight | forever DONE pass=10 fail=5 skip=1  WASTED (test-bug)
  run 5 q36c9 plateclick full | why test-bug | answers: Q5 is every plate given its hit area back from the start of a fade in and after a reversal; Q6 every plate given back in a fight and cleared after | forever DONE pass=11 fail=2 skip=0  WASTED (setup)
  run 6 q9adb plateclick fight | why setup | answers: Q6 is a plate that is cleared as a fight starts given its hit area back, and cleared again after | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Runs 2-4 measured a plate's hit area by mouseover, which also finds the
  unit's body: units walked, and CineMode's Shoulder Cam moved the plate.
- Run 4's control was undone at once by the module's own next update.
- Run 5 ran where CineMode keeps the only plate up: nothing to check.

## What would have caught it before the run
Run 1's own log: GetHitTestPoints answered "empty" for a cleared plate and
errored for one with a hit area. That read needs no mouse, camera or still
unit; it was there from run 1 and not used until run 5.

## Changes made because of it
- Engine rule forever.plate.hit-test-points
  (Tools/engine/rules/nameplates-units.lua): the read, and that mouseover
  can't measure a plate on a moving unit. known.py finds it.
- Dev/PlateClickTest.lua: plates read, not hovered; the fight step waits for a
  cleared plate before asking for the attack.

## Cause
cause: test-bug
