# Post-mortem: Feature: free mouse turning in Shoulder Cam
Date: 2026-12-16. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/free-look.md

## Runs (from the queue's history)
  run 1 q3ca7 freelook  | why first | answers: Q1 stays on by itself; Q2 works in a fight; Q3 a mouse button's job changed in a fight; Q4 what right and left clicks do; Q5 our cameras' reaction; Q6 Vignette rule mouselook; Q7 the pointer after | forever DONE pass=11 fail=1 skip=0
  run 2 q4550 freelook  | why next-build | answers: Q8 the tab drawn clean; Q9 key on/off, cam_mouselook, cameras wait with GamePadEnable on; Q10 the Vignette by cam_mouselook; Q11 window and chat let go and come back; Q12 the AFK camera never turns you; Q13 back after a right click, what the click does, the key in a fight | forever DONE pass=19 fail=1 skip=1
  run 3 q6152 freelook  | why missed-state | answers: Q9 why it dropped within a second and the 0.96 s start; Q11 without the taint error; Q13 the key off and on in a fight | forever DONE pass=11 fail=0 skip=0

## What went wrong
Run 3 (q6152) was avoidable. In run 2 (q4550), mlkey's "still on a second later" failed and its log gave no reason: the step logged state only before and after, not the moment it dropped, and Mouse Look kept no record of why it went off. Run 2 also errored twice because the test opened the character window from our code (TextStatusBar.lua:110, tainted). And the right click facing the mob started no fight, so the key in a fight got skipped: one step had leaned on a click to start a fight. In run 3 the drop didn't happen again, so its cause is still not known.

## What would have caught it before the run
For the drop: logging why at the moment of any state change from the first build (Mouse Look's last change and restarts, the buttons, the windows) would have explained it in run 2, with no rerun needed. For the taint: the known errors had no guard against opening a game window from test code, and the replay can't show taint. For the fight: a step that needs a fight should ask for one ("Hit the mob"), not hope a click starts it.

## Changes made because of it
- Camera/MouseLook.lua: ns.MouseLookLastChange() (when, why, the game's turning then, restarts after the game ended it), set in SetOurs and Tick, so any later run's log says why Mouse Look went off.
- Dev/CursorDriverTest.lua LookLine: logs the last change, the buttons, settings, windows and typing on every line; mlkey watches the second it's checked and logs the first drop.
- Tools/errors/known.lua freelook-test-character-window-taint: a check pattern ToggleCharacter\( (allowing only the three existing places), so the pre-commit errors check stops new test code opening the character window. Engine rule forever.taint.character-window-from-addon (Tools/engine/rules/ui-frames.lua).
- Dev/CursorDriverTest.lua mlfight: its own step that asks "Hit the mob", separate from the right click.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
