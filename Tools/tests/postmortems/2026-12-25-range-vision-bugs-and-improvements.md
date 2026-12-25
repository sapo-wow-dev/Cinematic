# Post-mortem: Range vision bugs and improvements
Date: 2026-12-25. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/name-icons.md, Tools/tests/range-items.md

## Runs (from the queue's history)
  run 1 q05f4 rangeitems  | why first | answers: Q1-Q8 on Forever: items that answer per yards, calm and in a fight, cost, before their data loads, swipe in a fight, art in the client | forever DONE pass=12 fail=0 skip=0
  run 2 q84a9 rangeitems  | why new-question | answers: Q1-Q8 on retail: items that answer per yards, calm and in a fight, cost, swipe in a fight, art in the client | retail DONE pass=12 fail=0 skip=0
  run 3 qc80e namestylepage views controls icons | why next-build | answers: Q3 icons right beside a real name at 100% and 150%; Q4 retail friendly players outside a dungeon; Q5 the Icons views and nine-row pages fit in real letters | forever DONE pass=9 fail=0 skip=0; retail DONE pass=9 fail=0 skip=0
  run 4 q0997 namestylepage icons | why new-question | answers: Q3 the band round icons and name at the right size, near and far names, measured and in a shot | forever DONE pass=3 fail=0 skip=0; retail DONE pass=3 fail=0 skip=0

## What went wrong
Two features in one session (the range probe, runs 1-2, one a client; name icons, runs 3-4). Run 4 was avoidable: run 3 passed every check while its shot showed the band on Forever a third too short.

## What would have caught it before the run
The offline stand-in gave every text a scale of 1. A text with a scale of its own, as Forever's near names have (PlateParts' own comment said 0.66), would have shown it. And run 3 took a shot of the band with no verdict on it.

## Changes made because of it
- Dev/NameStylePageTest.lua:505: every band measured against its name and icons.
- Tools/offline/nameicons.lua:150: texts with their own scale, and a plate grown under them.
- Tools/engine/rules/nameplates-units.lua:1795: the game fact.
- Plates/PlateParts.lua:1210: the one place that says how big a plate's text is drawn.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: game-fact
