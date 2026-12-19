# Post-mortem: Cover FlareUI's new health click button
Date: 2026-12-19. Runs: 4 (budget 3), 3 wasted. Ledger: Tools/tests/flareui-health-click.md

## Runs (from the queue's history)
  run 1 qec89 flareclick  | why first | answers: Q1 is the button hidden with the bar faded in CineMode; Q2 is it there and clickable in a fight with no blocked action; Q3 does the mouse on it count as hovering the bar; Q4 is it gone again after the fight | forever CUT-OFF  WASTED (cut-off)
  run 2 qabf8 flareclick  | why test-bug | answers: Q2 is the button there and clickable in a fight with no blocked action; Q3 does the mouse on it count as hovering the bar; Q4 is it gone again after the fight | forever DONE pass=2 fail=0 skip=1  WASTED (test-bug)
  run 3 qa8fc flareclick  | why test-bug | answers: Q2 is the button there and over the bar all fight; Q3 does your right-click reach it and count as hovering; if not, what was under the mouse | forever DONE pass=2 fail=3 skip=0  WASTED (test-bug)
  run 4 q0fb3 flareclick  | why test-bug | answers: Q2 is the button there and over the bar in a fight that shows the bar; Q3 does the mouse on it count as hovering the bar | forever DONE pass=4 fail=0 skip=1

## What went wrong
- qec89: no `gamepad = false` on the test (an existing user rule); cut off by switching UI mid-fight.
- qabf8: the fight step logged nothing while it waited, so a click that never came said nothing.
- qa8fc: the test assumed the bar shows in fights. The player's row is unticked; the test never read it.
- q0fb3: Wait at pull (on by default) still held the bar at the start of the fight, and no verdict looked at the bar itself.

## What would have caught it before the run
Reading the tester's saved settings (combatShow.prd, fightWaitPull) and every condition Frames.lua puts between a row's
tick and its frame showing (the Wait at pull hold) before writing the fight step. An offline run of the step was only
added at run 3.

## Changes made because of it
- Dev/FlareUIHealthClickTest.lua: gamepad = false; the fight step logs the fight's start and every press; setup ticks
  the row and turns Wait at pull off, both put back; a verdict that the bar itself came up.
- Tools/offline/flareclickrun.lua: the fight and setup steps run through the kit offline.
- Memory note fight-test-preconditions: what a test of a frame shown in fights has to set.
- Not made (outside this task's files): a `testqueue.py add` warning for a test with no `gamepad =` line.

## Cause
cause: test-bug
