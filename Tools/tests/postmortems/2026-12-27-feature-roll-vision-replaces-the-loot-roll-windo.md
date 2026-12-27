# Post-mortem: Feature: Roll Vision replaces the loot roll window
Date: 2026-12-27. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/roll-takeover.md

## Runs (from the queue's history)
  run 1 q4670 rollspot takeover | why new-question | answers: Q1: the game takes RollOnLoot and ConfirmLootRoll from an addon; Q2: its roll frames can be put out of sight with nothing blocked | forever DONE pass=9 fail=0 skip=0
  run 2 q6f18 rolllook takeover | why next-build | answers: Q9: the buttons, their art and the item's name fit on the Classic and Plain cards, a press works, the page's row fits | forever DONE pass=25 fail=0 skip=0
  run 3 q2ac8 rolllook takeover | why next-build | answers: Q9: the name's box ends before the buttons, a long name takes two lines, the picture has its time bar | forever DONE pass=28 fail=2 skip=0
  run 4 qcb7c rolllook takeover | why next-build | answers: Q9: a long name's two lines sit inside the Classic card's name box | forever DONE pass=30 fail=0 skip=0

## What went wrong
Run 3 was avoidable: run 2's samples had only short names, so it couldn't show a long one. Run 4 came from run 3's shot: a long name sat a line too low on the Classic card. Run 3's two fails were the check's own: GetNumLines counts the lines cut off too.

## What would have caught it before the run
A long item name in run 2's samples, and a check that the name's box ends before the buttons. Offline has no text layout, so where wrapped text sits needs the game.

## Changes made because of it
Dev/RollLookTest.lua:507: the first sample has a long name, and the check measures the letters' height against its spot instead of GetNumLines. Dev/RollLookTest.lua:513: the name's box must end before the buttons. Tools/offline/rollpage.lua: the page's picture must show the time bar.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
