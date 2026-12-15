# Post-mortem: Respect Blizzard setting rework
Date: 2026-12-15. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/names-without-nameplates.md

## Runs (from the queue's history)
  run 1 q4df6 namesalone follow | why first | answers: Respect Blizzard setting merged into main, never run in game: (1) do the three nameplate keys turn your own setting over with the box ticked and show the right message in place of the game's Turned Off, in and out of a fight; (2) do hidden plates stay click-through in a fight; (3) can plate settings change mid-fight on this client (else the in-fight keys skip); (4) no deverror/BLOCKED lines | forever DONE pass=38 fail=0 skip=0
  run 2 q8566 namesalone follow | why new-question | answers: friendly key hides/shows a group member's bar with the box ticked; unticked the message is right and the bar stays; held back plates take no clicks in a fight; fight lock on plate settings on this client | forever DONE pass=39 fail=0 skip=1
  run 3 q21dc namesalone follow | why missed-state | answers: friendly key hides/shows a group member's bar with the box ticked; unticked the message is right and the bar stays | forever DONE pass=39 fail=0 skip=1

## What went wrong
Run 3 (q21dc) wasted: it ran with the state line saying group 0 again, so the friendly key's group-member part skipped a second time with the same reason. Not known: whether a second character was invited at all, or the plate just wasn't a party member's; the skip text could not tell the two apart. The run queue warned no addon code had changed since run 2.

## What would have caught it before the run
The state line's group count (group 0) was already in run 2's log; a preflight on it before queueing run 3 would have caught it. Run 2's skip should have named the cause.

## Changes made because of it
Dev/NamesAloneTest.lua (the friendly key part, r:Skip near the GroupPlates() check): the skip now says 'not in a group (group 0)' or 'in a group, but no group member's plate in view', so a skip names its own cause. Not made: a queue check that refuses a rerun whose last skip was a missing state (it would need the queue to read skip reasons).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
