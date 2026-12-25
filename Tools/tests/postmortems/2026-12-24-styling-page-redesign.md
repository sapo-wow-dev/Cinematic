# Post-mortem: Styling page redesign
Date: 2026-12-24. Runs: 3 (budget 3), 2 wasted. Ledger: Tools/tests/plate-is-the-menu.md

## Runs (from the queue's history)
  run 1 q5557 platestyle  | why first | answers: Q3-Q9: views fit in real letters, pictures and Back look right, arrow keys, a kind's own height and width on a real plate, the game's aggro setting, cost | forever DONE pass=20 fail=2 skip=0  WASTED (test-bug)
  run 2 q2b46 platestyle views themes | why test-bug | answers: Q3 every view fits in real letters, Q4 the pictures' numbers and the grid's Back, Q10 no scroll bar | forever DONE pass=7 fail=0 skip=0  WASTED (test-bug)
  run 3 q20d7 platestyle views themes | why test-bug | answers: Q10: no scroll range on any view, the first one too; Q11: the big plate's name is where yours is after the theme pictures are drawn | forever DONE pass=8 fail=0 skip=0

## What went wrong
- q5557: a frozen game (6.1 s, the test's own backup making every settings page) counted as the wait's whole timeout; a plate's height measured while still easing. Its shots also showed two real bugs no check read: 23 px of empty scroll, the theme pictures' debuff numbers.
- q2b46: all checks passed, yet its shots showed two more: 3 px of scroll left on the first view, the big plate's name left in the bar.

## What would have caught it before the run
Offline: the scroll range asked for instead of the lowest row against the canvas (the wrong edge), and name setups tried several in a row, not only two.

## Changes made because of it
- Kit: a wait looks at least 10 times before giving up (Dev/TestKit.lua:1544).
- The test reads each view's scroll range (Dev/PlateStylePageTest.lua:201) and the big plate's name's place (:281), so a shot isn't the only witness.
- Offline: rows measured against the window's own edge (Tools/offline/platepage.lua:247); 600 walks of name setups (Tools/offline/platelayout.lua:969).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
