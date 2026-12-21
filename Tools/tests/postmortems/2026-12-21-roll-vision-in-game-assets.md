# Post-mortem: Roll vision in-game assets
Date: 2026-12-21. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/roll-look.md

## Runs (from the queue's history)
  run 1 q8a60 rolllook  | why first | answers: Q1 the loot roll atlases exist, Q2 the parchment and tray draw under the words, Q3 the cast bar sits clear, Q4 Plain is unchanged | forever DONE pass=9 fail=3 skip=0  WASTED (test-bug)
  run 2 q336e rolllook  | why test-bug | answers: Q3 the cast bar sits clear on live cards at text 100% and 140%, Q4 Plain is unchanged | forever DONE pass=10 fail=2 skip=0
  run 3 q2706 rolllook  | why next-build | answers: Q3 the small card's words stay clear of the tray at text 100% and 140% | forever DONE pass=12 fail=0 skip=0
  run 4 q40c4 rolllook  | why missed-state | answers: Q6: ticking the boxes changes the preview with no error | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Run 1: no card came up; the test didn't set outsideCineRoll with CineMode off.
- Run 2: two FAILs from the test asking for the border before the pick (it also found a real 140% overlap).
- Run 4: ticking Classic on the page threw. Runs 1-3 and the offline check set the value in code and then called
  RefreshRollStyle, so none took the player's path. The user hit the error.

## What would have caught it before the run
- Run 1: an offline walk of the test counting cards with CineMode off (it showed 0 without the setting).
- Run 4: clicking the real box in the test, or redrawing offline before the refresh call.

## Changes made because of it
- .claude/skills/test/SKILL.md, after "A menu change": settings are changed by clicking their control.
- Tools/offline/rolllooks.lua "switched to ... live": redraws without RefreshRollStyle.
- Dev/RollLookTest.lua step "switch": ticks the boxes on the Style tab.
- Visions/RollWindow.lua FillCard (dressedClassic); Tools/errors/known.lua rollcard-look-switch-parts-missing.
- The CineMode line (run 1) is already in the skill; the test now sets outsideCineRoll.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
