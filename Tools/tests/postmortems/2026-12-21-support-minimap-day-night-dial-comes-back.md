# Post-mortem: Support: minimap day/night dial comes back
Date: 2026-12-21. Runs: 3 (budget 3), 1 wasted. Ledger: Tools/tests/minimap-dial.md

## Runs (from the queue's history)
  run 1 q875b minimapsquare dialfade dialreload diallogin | why first | answers: Q1 dial after CineMode on/off, Q2 zone bar the same, Q3 after login | forever DONE pass=6 fail=4 skip=0
  run 2 q342f minimapsquare hide dialfade dialreload diallogin | why next-build | answers: Q4 with the fix, hidden after CineMode on/off and after login; Q5 unticking still brings them back | forever DONE pass=9 fail=3 skip=0  WASTED (test-bug)
  run 3 q84e6 minimapsquare hide | why test-bug | answers: Q5 unticked, the zoom buttons, zone bar and dial come back | forever DONE pass=4 fail=0 skip=0

## What went wrong
Run 2 (q342f): the old "hide" step, run without step 1, ticked the Hide boxes with the Minimap page still off, so its
three checks failed and "back again" passed for nothing. Run 1 also had two false FAILs (parts checked as hidden
before the box was ticked).

## What would have caught it before the run
Reading the step for what it took from an earlier step (the page on, set by step 1) before queuing it alone.

## Changes made because of it
Dev/MinimapSquareTest.lua:242: the hide step turns the Minimap page on itself. Dev/MinimapSquareTest.lua:88: the
"before the tick" line only logs. No kit or queue change: a check for "this step relies on an earlier step's setting"
would need the queue to know which settings each step reads.

## Cause
cause: test-bug
