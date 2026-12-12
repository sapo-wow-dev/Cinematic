# Post-mortem: Feature: error text as Interface row + per-error hide
Date: 2026-12-11. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/error-types.md

## Runs (from the queue's history)
  run 1 qe8b4 errortypes  | why first | answers: count+cost of GetGameMessageInfo list; runtime hidden list; SetMessageTypeEnabled from addon stops a line before AddMessage, restores, key taint | forever DONE pass=5 fail=0 skip=0
  run 2 qcba2 errortypes hide row page | why next-build | answers: Q4 one spell error hidden with the others shown once each; Q5 the row hides and shows the real frame in CineMode, the page's switch outside it; Q6 the page opens with no overlaps, its search cost | forever DONE pass=14 fail=0 skip=0
  run 3 q817d errortypes hide row page | why next-build | answers: Q7 an error with a blank filled in is hidden, and its cost; Q8 with Menus & Info off the page's switch hides the text in and out of CineMode; Q9 the page under its own icon, first search match in view, off card named right | forever DONE pass=18 fail=0 skip=0

## What went wrong
- Run 3 (q817d): "and in CineMode" was a false PASS. The kit turns CineMode off each second; the step turned
  it on without cineAllowed and waited 1 s, so the frame was read outside CineMode (its own log line says
  "CineMode false"). That state is proven offline only (errortext.lua, 96 states).
- Run 2 (qcba2): avoidable in part. The search results below the fold and the off card's wrong name were
  layout, seen only in its screenshots; the search cost was timed around the wrong call (0.0 ms).

## What would have caught it before the run
- The verdict reading CineMode itself, not only the frame's alpha.
- Run 2's layout: the Menu Lab's drawing of the page, looked at with a search typed in.

## Changes made because of it
- Dev/TestKit.lua:1637 and :517: once the kit turns CineMode off in a step, that step's later verdicts say "the
  kit turned CineMode off in this step: no proof of CineMode". Checked by Tools/offline/testkit.lua:121
  (with and without cineAllowed, and the next step unmarked), both clients.
- Dev/ErrorTypesProbe.lua:223: the row step sets cineAllowed, and that verdict also needs CineMode on.
- The page step's "the first match shows without scrolling" (added after run 2) passed in run 3.

## Cause
cause: test-bug
