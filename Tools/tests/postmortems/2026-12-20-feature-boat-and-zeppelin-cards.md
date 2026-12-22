# Post-mortem: Feature: boat and zeppelin cards
Date: 2026-12-20. Runs: 4 (budget 3), 1 wasted (the history says 2: see run 3 below). Ledger: Tools/tests/boat-cards.md

## Runs (from the queue's history)
  run 1 qed4f boatprobe  | why first | answers: Q3-Q7 in Tools/tests/boat-cards.md: reads aboard, NPC yells, crew plates, other events, loading screen | forever DONE pass=1 fail=0 skip=0
  run 2 q1c67 boatprobe  | why new-question | answers: Is a boat's crossing and dock wait the same every time (fixed loop)? Do addon messages send on Forever (whisper to self, guild, party)? | forever DONE pass=6 fail=1 skip=0  WASTED (test-bug)
  run 3 qadd0 boatprobe  | why test-bug | answers: Does the live counter match the user's own crossing count (the loop step was reported busted in q1c67)? | forever DONE pass=6 fail=0 skip=0  WASTED (test-bug)
  run 4 q18aa boatprobe  | why test-bug | answers: Reevaluation Unknown 1-3, 5-7: do the aboard speed rules hold walking on a moving deck and stay off a mount and a fall; area points, guild roster zone, vehicle reads, facing | forever DONE pass=12 fail=0 skip=0

## What went wrong
- Run 2 (q1c67): the loop step showed no progress, so the user took it as broken although it had counted 4 crossings. Its whisper-to-self check was a FAIL for something that was only a fact to learn.
- Run 3 (qadd0): not wasted. It passed and settled the loop. The history marks it so because run 4 was queued with --why test-bug, which meant a fix to the unrun run 4 (a made-up tooltip step), not run 3.
- Run 4: its first hand-over had long instructions the user found confusing, and a "point at the boat" step for tooltips boats don't have. Both were fixed before it ran.

## What would have caught it before the run
- A wait that counts something shows the count (run 2).
- Asking "does a boat have a tooltip?" before writing a step about it (run 4).
- Walking on deck was knowable in run 2: the aboard rule should have been probed walking then, which would have saved run 4.

## Changes made because of it
- Dev/BoatProbeTest.lua:251 and :599: the loop wait shows a live crossing count (lp.Status through r:Sub).
- Dev/BoatProbeTest.lua: the whisper-to-self check is an info line, not a verdict; the tooltip step and its helper are removed.
- Tools/engine/rules/ui-frames.lua, forever.transport.ship-reads: the aboard rule that holds while walking, so the next transport test starts from it.
- Not made: a skill line for the queue's "test-bug" also covering an entry that never ran. It would need a separate --why, or the queue not marking the earlier run wasted when the replaced entry never ran.

## Cause
cause: test-bug
