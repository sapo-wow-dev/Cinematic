# Post-mortem: Feature: floating gains card
Date: 2026-12-21. Runs: 8 (budget 3), 1 wasted. Ledger: Tools/tests/gains-card.md

## Runs (from the queue's history)
  run 1 q46a7 gainscard  | why first | answers: Q1 Q2 Q3 Q4: line formats read, card spot beside default bars and in CineMode, tooltip, one real loot | forever STOPPED pass=7 fail=1 skip=0  WASTED (stopped)
  run 2 q3216 gainscard  | why test-bug | answers: Q2 Q3 Q4: card spot beside default bars and in CineMode, tooltip, one real loot; whether the Gains tab opens by name | forever DONE pass=13 fail=0 skip=0
  run 3 qbcb3 gainscard tab cine | why missed-state | answers: Items dropdown shows its choice; the CineMode card sits inside the bottom bar | forever DONE pass=3 fail=0 skip=0
  run 4 q1e5f gainscard full | why user-redo | the one-line card left of the real bars | forever DONE pass=15 fail=0
  run 5 q93dd gainsflow  | recorder for the batching plan (timing of veins, fights) | DONE pass=1
  run 6 qcaed gainscard  | the tally build | DONE pass=20 fail=2
  run 7 qffde gainscard tab tooltip | missed-state, the two fails with readings | DONE pass=5
  run 8 qd756 gainscard tooltip | missed-state, the same with CineMode on | DONE pass=3

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- Run 1 stopped on the test's own log line: InTheWay returned no value, so tostring() had none. Wasted.
- Run 3 was avoidable in part: the blank dropdown and the card over the bar edge were faults only a shot showed.
- Run 4: the boxed card was built without reading how our cards are drawn, and its spot ignored bottom-center bars the user had named.
- Runs 7 and 8 were avoidable: run 6's two FAILs logged nothing about why, and the tooltip step only had CineMode on
  when an earlier step left it on, so run 7 alone tested a different state. Neither fail recurred.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- Run 1: running the whole kit test offline before queueing it.
- Run 3: nothing offline draws the page or the letterbox; the fold count and the letterbox spot can be pinned offline.
- Run 4: a mock on the user's own screen, in the real card style, before the first build.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Tools/offline/gainscardkit.lua:1 replays the whole kit test offline (would have stopped run 1).
- Tools/offline/gainscard.lua:106 (InTheWay returns a value), :127 (no "1 other items"), :133 (letterbox spot).
- The dropdown's choice shape has no check; only the shot shows it.
- Tools/offline/gainscard.lua now pins the spot beside the bars and gryphons (the "Where" block).
- Dev/GainsCardTest.lua: Shown() and Tooltip() log the page's and tooltip's state beside the verdicts, and the tooltip
  step turns CineMode on itself, so it tests the same state run alone or in the full set.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
