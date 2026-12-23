# Post-mortem: Dylan.diff analysis
Date: 2026-12-23. Runs: 11 (budget 3), 1 wasted. Ledger: Tools/tests/ownsync.md

## Runs (from the queue's history)
  run 1 qe862 ownsync  | why first | answers: Q1 share of every-frame runs finding a change no callback announced; Q2 which frames; Q3 idle vs active; Q4 sync cost among sections | forever DONE pass=5 fail=0 skip=0
  run 2 q7a6e ownsync  | why new-question | answers: Q4 sync cost in ms (deep); Q5 why the 3 party frames change every frame (alpha secret or a number, hooked or not) | forever DONE pass=6 fail=0 skip=0
  run 3 qb95b ownsync  | why confirm | answers: Q4 sync cost after the fix (deep and not deep); confirm the 3 party frames stop changing every frame | forever DONE pass=6 fail=0 skip=0
  run 4 q354a ownsync setup | why new-question | answers: Q7 how many of the own-alpha frames are hooked, which are not | forever DONE pass=3 fail=0 skip=0
  run 5 q8bde ownsync  | why confirm | answers: Q4 sync cost after the subset; Q8 no unlisted EllesmereUI frame flickers | forever DONE pass=6 fail=0 skip=0
  run 6 qe3e8 ownsync deep events | why new-question | answers: Q9 what the rest of the 0.185 ms Update tick is; Q10 cost of a CineMode switch and a pull | forever DONE pass=1 fail=4 skip=0  WASTED (test-bug)
  run 7 q49d8 ownsync deep events | why test-bug | answers: Q9 rest of the update tick; Q10 cost of a CineMode switch and a pull | forever DONE pass=4 fail=0 skip=0
  run 8 qe33b ownsync deep | why next-build | answers: Q11 which part of the rescan is slow in game | forever DONE pass=1 fail=0 skip=0
  run 9 q0310 ownsync deep | why confirm | answers: Q12 the scan's ms after the gate, walks skipped | forever DONE pass=1 fail=0 skip=0
  run 10 q1d57 ownsync idle deep | why missed-state | answers: non-deep Update tick and total after the gate; the addon-frames walk counters | forever DONE pass=2 fail=0 skip=0
  run 11 q2cb5 ownsync gate | why missed-state | answers: Q12 the gate's saving in one state (runs 9 and 10 had a different addon set from run 8) | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Run 6: a deep recording threw Dev/Uncovered.lua:56 x100 (a parent a tainted hook could not index), the safety suspended Cinematic, so the run measured nothing. Also a 120 s window was shorter than the 146 s pull.
- Runs 10 and 11: runs 9 and 10 were compared with run 8 although only 2 addons were loaded, against 14 in run 8. The 355 to 22 ms figure mixed the gate with a smaller UI. Run 11 was the same-session A/B that settled it (54.4 to 24.4 ms).
- The queue's wait printed its result but did not wake the session, so the log was read late.

## What would have caught it before the run
- Run 6: an offline check with a parent whose __index errors (now Tools/offline/uncovered.lua).
- Runs 10 and 11: comparing the loaded-addon lists of the two logs before quoting a before/after; the context line already had them.

## Changes made because of it
- Dev/Uncovered.lua:56 NewestChild, called in a pcall at :68, plus the offline check in Tools/offline/uncovered.lua.
- Dev/OwnSyncTest.lua:213 the gate step: one session, gate off then on, logs the addon list at :219 and a verdict that the on half is cheaper. A before/after is now one run, never two runs compared.
- Frames.lua:1687 counters for walks made and "no addon's walk is on", so a skip is told from a walk that was never on.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
