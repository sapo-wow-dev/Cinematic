# Post-mortem: Interface style pages
Date: 2026-12-25. Runs: 3 (budget 3), 2 wasted. Ledger: Tools/tests/unitstylepage.md

## Runs (from the queue's history)
  run 1 q25dc unitstylepage  | why first | answers: Q1 do all views fit in real letters and art; Q2 does every control work and undo in game; Q3 does a frame's own setting reach the real player frame; Q4 what the pages cost | forever DONE pass=24 fail=2 skip=0; retail DONE pass=24 fail=2 skip=0  WASTED (test-bug)
  run 2 q5887 unitstylepage views controls | why test-bug | answers: Q2 do a cast bar's own controls all work and undo in game; Q5 do the Bars and Spell name boxes sit right and is the dark line over the spark gone | forever DONE pass=13 fail=0 skip=0  WASTED (test-bug)
  run 3 qfee0 unitstylepage views controls | why test-bug | answers: Q2 do a cast bar's own controls all work and undo in game; Q5 do the Bars and Spell name boxes sit right and is the dark line over the spark gone | retail DONE pass=13 fail=0 skip=0

## What went wrong
- Run 1: the controls step counted a cast bar's own controls while the player's bars go by "The game's", so they were off: 2 fails that said nothing. Its pictures did show two highlight boxes in the wrong place.
- Runs 2 and 3: one on each client, to use those controls and see the boxes. Both settled. The dark line's fix was a guess and did nothing.

## What would have caught it before the run
- The offline rehearsal ran on default settings: with the player's saved cast bar choices ("The game's") it would have failed the same way.
- The boxes: comparing each box with the part it's meant to cover, not only that it can be clicked.
- The line: only a list of what the sample draws at that spot.

## Changes made because of it
- Dev/UnitStylePageTest.lua:63: the test sets the cast bars to follow All's look first, whatever the player has.
- Dev/UnitStylePageTest.lua:219: every view checks the Bars and Spell name boxes against the parts they cover.
- No change for the dark line: its cause is open (ledger), and it needs that list from the next run.

## Cause
cause: test-bug
