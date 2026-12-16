# Post-mortem: Frame change log
Date: 2026-12-16. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/why-changes.md

## Runs (from the queue's history)
  run 1 q925b whychanges all | why first | answers: Q6 button inside the window, nothing covered; Q7 every row's frame hooked clean, stand-in named on its frame, verdict counts the fight; Q8 redraw cost | forever DONE pass=16 fail=0 skip=0
  run 2 q45c4 whychanges all | why next-build | answers: Q10 CineMode switch-on is one fold line, almost none skipped as too fast, it opens to the names, the fight is still named; plus Q6-Q8 again | forever DONE pass=18 fail=0 skip=0
  run 3 q5de6 whychanges all | why new-question | answers: does a second click shut the fold in game; Q10 again | forever DONE pass=19 fail=1 skip=0  WASTED (test-bug)
  run 4 q6a74 whychanges all | why test-bug | answers: does a click shut the fold mid-fill and the fill stop; how many frames and what worst frame for 156 names (q45c4: 38.5 ms in one); the second click shuts it; Q10 again | forever DONE pass=24 fail=0 skip=0

## What went wrong
Run 3 (q5de6, wasted): the step kept a fold's list row from before the first click and clicked it again. A newer line (Player frame, "set its opacity") had come above the fold, so that row held another line and the click did nothing. It looked like a code bug ("the second click doesn't shut the fold") for two runs: run 2's second shot showed it, run 3's new check failed. The code was right.

## What would have caught it before the run
The offline check, which clicked the fold once and never ran the same sequence the in-game step does (a kept row, a newer line above it). Run 2's own shot already showed the cause (two newer lines above the open fold) and was read as a bug instead.

## Changes made because of it
- Tools/offline/whychanges.lua:576: a newer line above the fold now moves its row; the check pins that a kept row is another line's and a row found again shuts and reopens the fold.
- Dev/WhyChangesTest.lua:209: the step finds the fold's row again at each click (FoldRow), not a kept one.

## Cause
cause: test-bug
