# Post-mortem: Console flight path times
Date: 2026-12-18. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/flight-estimate.md

## Runs (from the queue's history)
  run 1 q1a70 flightnodes  | why first | answers: Q2 node positions to world yards, Q3 names agree with TaxiNodeName, Q4 hops listed, Q5 all nodes of a continent, Q6 second continent | forever DONE pass=6 fail=1 skip=1
  run 2 q9435 flighttrace  | why new-question | answers: Q8: why Stormwind to Darkshire takes 116.6 s but 87.8 s back (longer path, lower speed, waiting at the ends, or our takeoff and landing marks) | forever DONE pass=3 fail=0 skip=0
  run 3 q2cdd flightestimate  | why next-build | answers: Q9: the estimate is made at the pick in game, drives the time left, the card shows none, its error against our timed routes | forever DONE pass=7 fail=0 skip=0
  run 4 q8d06 flightnodes  | why new-question | answers: Q6: do Kalimdor nodes read the same (world yards, hops, names) so the path factor can be checked there | forever DONE pass=7 fail=0 skip=0

## What went wrong
No run was wasted (4 runs, each answered its question), but run 4 was avoidable. Run 1 (q1a70) put two continents in one test (a second step "other continent"), and the user reported it as a trip in one test ("split this up"). The step was removed and Kalimdor became its own run (q8d06) later, so the same dump ran twice. Also in run 1 the flightnodes verdict "every route listed its hops" failed because my expectation was wrong (the game lists no hops for most DISTANT routes), a false FAIL that cost a re-read. Run 2 (q9435) logged `route nil`: the test read Cinematic's own route at takeoff, before the tick set it. That did not change the result.

## What would have caught it before the run
The first two were knowable before run 1: the memory rules "tests start where the user is" and "fewest actions" already say a test must not ask for two places, and the game's own export (Blizzard's taxi code) shows hops are only listed for routes the current node reaches. The route-nil bug shows in an offline stand-in only if the stand-in sets the route after takeoff, as the game does.

## Changes made because of it
- Dev/FlightTraceTest.lua:53 and the sample loop (about :66-77): Cinematic's route and start are read one second into the flight, once, instead of at takeoff, so the log has the route. Offline check Tools/offline/flighttrace.lua passes, luacheck clean.
- Dev/FlightNodesTest.lua: the second-continent step was removed in run 1 and its hops verdict relaxed to "some routes listed hops" (already in the committed test).
- Tools/engine/rules/ui-frames.lua: rule forever.taxi.nodes-world-yards records that hops are listed only for some routes.
- Not made: a kit check that refuses a test whose steps need two different places. Testscan.py already reads each step's asks; it would need a "needs a place" marker per step, which no test has yet, so there is nothing to scan. Left as an idea, not a change.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug (run 1: two continents in one test, a wrong hops expectation; run 4 was then the split-off Kalimdor run)