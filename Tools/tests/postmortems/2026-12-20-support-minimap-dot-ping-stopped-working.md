# Post-mortem: Support: minimap dot ping stopped working
Date: 2026-12-20. Runs: 4 incl. the skipped q2489 (budget 3), 3 wasted. Ledger: Tools/tests/dot-sweep-parked.md

## Runs (from the queue's history)
  run 1 qd9cd dotsweep ping | why test-bug | answers: Q11: on current code, is a dot found from the parked minimap pinged, and is the ping seen on the map | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 2 q8e5f dotsweep ping | why test-bug | answers: Q11: on current code, is a dot found from the parked minimap pinged, and is the ping seen on the map | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 3 qc791 dotsweep ping | why test-bug | answers: Q11: on current code, is a dot found from the parked minimap pinged, and is the ping seen on the map | forever DONE pass=2 fail=0 skip=0

## What went wrong
- q2489 (skipped by the user after 90 s): the wait said only "stand near a dot" and never said what it lacked; a Paladin, tracking not checked.
- qd9cd: the quest reveals held the map up in Elwynn, so it never faded; the step did not turn them off though step areas of the same test does.
- q8e5f: the step turned Nearby Dots off to clear a held dot; with it off the faded map shrinks and never parks (Frames.lua:2826 KeepMinimapFullSize, :2845), so the wait for "parked" could not end.

## What would have caught it before the run
Reading Frames.lua SetEntryAlpha (2826-2854) before writing the step: parking needs Nearby Dots ON. Copying the setup lines of the sibling step (areas) instead of writing them new.

## Changes made because of it
Dev/DotSweepParkTest.lua step ping: turns the quest reveals off, keeps Nearby Dots on and passes dots over (devSkipDotsTill) till parked, and its wait names what blocks it (no tracking / in a fight / not parked) with a "still up" line after 20 s and a fail after 45 s. Not made, would need: a kit helper r:WaitState(label, fn, reasonFn, secs) that logs the blocker for every wait, so no test writes its own.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
