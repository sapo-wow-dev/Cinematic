# Post-mortem: Cover ControllerForever v4.2.7's new frames
Date: 2026-12-28. Runs: 6 (budget 3), 3 wasted. Ledger: Tools/tests/cf-keyboard.md

## Runs (from the queue's history)
  run 1 qeca9 cfkeyboard  | why first | answers: Q1 the game's bars never flicker behind its keyboard bars; Q2 its bars follow the game's rows; Q3 each new row hides and comes back | forever DONE pass=27 fail=7 skip=0
  run 2 q2bb7 addonkit ControllerForever | why new-question | answers: Q4 every frame on screen covered in gamepad mode with 4.2.8, no undeclared difference | forever CUT-OFF  WASTED (cut-off)
  run 3 qcc3a cfkeyboard  | why test-bug | answers: Q2 its bars follow the game's rows; Q3 each new row hides and comes back; Q5 no part left at 0 after a login with CineMode on | forever DONE pass=34 fail=0 skip=0  WASTED (test-bug)
  run 4 q7f8a addonkit ControllerForever | why test-bug | answers: Q4 every frame on screen covered in gamepad mode with 4.2.8, no undeclared difference | forever DONE pass=14 fail=0 skip=20
  run 5 q7526 cfpadrow | why new-question | Q6 its bind buttons after a login, Q7 the D-pad under its row | forever 3 pass 5 fail  WASTED (test-bug)
  run 6 qf3c4 cfpadrow | why test-bug | Q6, Q7 | forever DONE pass=8 fail=0 skip=0

## What went wrong
- q2bb7: the ready recipe told the user to turn the gamepad UI on, which reloads by itself; the run's pick-up wasn't saved.
- qcc3a: not really wasted, it proved the fix for what qeca9 found.
- q7526: the solo banner is a click-to-undo button, on screen beside the test's own Reload; it was clicked and the addon was gone for the steps that mattered. CineMode turned off by its key was back on at the control login.
- December's q6c32 took our own 0 for the addon's choice, so the LB and RB bug stayed in for weeks.

## What would have caught it before the run
- The real login fade (its fadeOne) in the offline stand-in: it reproduced the LB and RB bug at once when tried.
- A test step that stops when the addon under test isn't loaded.

## Changes made because of it
- Dev/AddonTest.lua, the solo banner at login: not clickable, and mostly not shown, while a test runs.
- Dev/ControllerForeverSupportTest.lua: PastVeil stops the test when the addon is gone; the padui recipe button saves the pick-up; CineMode at login set by fadeUI.
- Tools/offline/controllerforever.lua checks 10 and 11: its login fade as it really runs.

## Cause
cause: test-bug
