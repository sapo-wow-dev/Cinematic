# Post-mortem: Quest area not showing
Date: 2026-12-21. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/dot-sweep-parked.md, Tools/tests/quest-track-owed.md

## Runs (from the queue's history)
  run 1 qd7c3 trackowed  | why first | answers: Q1: after a /reload is the owed box back on and the note cleared | forever DONE pass=3 fail=0 skip=0
  run 2 qe670 dotsweep areas | why confirm | answers: Is the quest area outline still absent during a search with the minimap hidden, now that the search saves its note | forever DONE pass=4 fail=0 skip=0  WASTED (setup)
  run 3 qf95a dotsweep areas | why setup | answers: Does the control draw the arc from the area's edge, and are the 6 normal shots then free of it | forever DONE pass=4 fail=0 skip=0
  run 4 qb84d trackowed  | why next-build | answers: Q3 repair at login, Q4 the box's place and clicks, Q5 saved per account or character | forever DONE pass=12 fail=0 skip=0

## What went wrong
- Run 2 (qe670, wasted): the control shots drew no arc, so the clean shots showed nothing about the look.
- Run 3 (qf95a): meant to be at the area's edge, ran from the same spot; same result.
- Outside the runs: the user was told twice to tick Track Quest POIs in the tracking menu, which doesn't list it.

## What would have caught it before the run
- Runs 2 and 3: nothing offline. A check that the spot can draw the arc would need a probe we don't have.
- The menu advice: reading the game's menu code (Camelot/MinimapConstants.lua) before giving it.

## Changes made because of it
- Tools/engine/rules/ui-frames.lua, forever.minimap.questpois-not-in-menu: known.py now says the menu hides it.
- Dev/DotSweepParkTest.lua, step areas: the control's verdict says no arc means not proven.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: setup
