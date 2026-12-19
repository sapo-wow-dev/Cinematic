# Post-mortem: Left nav menu expansion in gamepad
Date: 2026-12-19. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/gamepad-left-list-fold.md

## Runs (from the queue's history)
  run 1 qc087 padfold  | why test-bug | answers: Q3 the fix draws each section's lines, controller and mouse, against a fix-off control | forever DONE pass=6 fail=0 skip=0
  run 2 qea2d padopen  | why new-question | answers: Q6 our binding wins over the game's A; Q7 nothing blocked when the arrow is clicked securely; Q8 where the cursor ends up; Q9 D-pad left reaches the arrow | forever DONE pass=2 fail=1 skip=1
  run 3 q0609 padopen  | why next-build | answers: one press with the built menu; A on an open line left to the game; A given back on close; Options in a fight after it, nothing blocked | forever DONE pass=2 fail=2 skip=0  WASTED (test-bug)
  run 4 q0616 padopen  | why test-bug | answers: can Options be opened in a fight with the controller after using the pad A, is A the game's on a closed line then, is anything blocked | forever DONE pass=3 fail=1 skip=0
  run 5 q7ca4 padopen  | the held-page fix, walked in a fight | forever DONE pass=3 fail=0 skip=1 (walk skipped partway; the user's issue: A goes to the Cinematic line)

## What went wrong
- Run 3 (q0609): both FAILs were the test's. "open" counted a second press on
  another line; "again" assumed the cursor was still on the opened line.
- Run 3 (q0609): the fight step PASSED with no fight going and Options shut, so
  run 4 was needed just for that step.
- Run 4 (q0616): the one FAIL is a real error, found outside the A button
  (a page's tabs built in the fight).

## What would have caught it before the run
- Writing each verdict against what a player does quickly (presses again,
  moves on), and making a fight verdict require InCombatLockdown and the
  wanted line in the wait itself, not a "Pressed it" button.

## Changes made because of it
- Dev/PadOpenTest.lua step "fight": the wait is InCombatLockdown() and
  OnClosed() (the cursor on a closed line), so it can't pass outside a fight.
- Dev/PadOpenTest.lua step "open": the verdict is the first press's own line.
- Tools/engine/rules/ui-frames.lua forever.settings.page-build-in-fight-gamepad-blocked.
- No kit-wide check was made: it would need the kit to know which steps are
  fight steps.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
