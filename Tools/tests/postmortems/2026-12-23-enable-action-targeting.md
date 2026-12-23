# Post-mortem: Enable action targeting
Date: 2026-12-23. Runs: 8 (budget 3), 4 wasted. Ledger: Tools/tests/mouse-aim.md, Tools/tests/softmark.md

## Runs (from the queue's history)
  run 1 q3ef3 softmark  | why first | answers: Q2 icon shown, Q3 plate by token vs scan, Q4 event, Q5 flicker gaps, Q6 anchor a box, Q7 hard vs soft, Q8 fight, Q9 unit reads | forever DONE pass=10 fail=4 skip=0  WASTED (setup)
  run 2 q6f5e softmark  | why setup | answers: Q2 icon shown, Q3 plate by token vs scan, Q6 anchor a box, Q8 fight, Q9 unit reads, Q5 which hold time | forever DONE pass=16 fail=3 skip=0
  run 3 q6714 freelook aimhover aimclick aimfight | why new-question | answers: mouse-aim Q4 point, Q5 left click interact, Q6 right click soft pick, Q7 objects, Q8 fight | forever DONE pass=3 fail=0 skip=0  WASTED (test-bug)
  run 4 qd095 freelook aimclick aimloot | why test-bug | answers: mouse-aim Q5 left click interact, Q6 right click soft pick, Q7 objects, Q8 switch target | forever DONE pass=4 fail=0 skip=3
  run 5 q5643 freelook mlmenu mlclick mlloot | why next-build | answers: mouse-aim: talk, loot and target switch by left click through the built box; pointer setting on and put back | forever DONE pass=10 fail=1 skip=0  WASTED (test-bug)
  run 6 qa058 freelook mlloot | why test-bug | answers: mouse-aim: target switch by left click | forever DONE pass=0 fail=1 skip=0
  run 7 q9ca8 freelook mlloot mlclick | why new-question | answers: Q8 switching enemies by clicking; Q5 loot and talk with the new action; does Mouse Look stay on after the click | forever CUT-OFF  WASTED (cut-off)
  run 8 qc24b freelook mltarget | why new-question | answers: Q8: can a click switch enemies while Mouse Look is on (Shift + left = TARGETMOUSEOVER) | forever DONE pass=2 fail=0 skip=0

## What went wrong
- Run 1 (softmark): setup did not hold (CineMode turned off by the kit).
- Run 3: fixed 12 s windows where no click was made, and the step still passed.
- Run 4: 60 s to travel to mobs; two asks skipped.
- Run 5: the switch click did not log what was pointed at.
- Runs 5 to 7: target switching was tried with "interact" and then the right click's action, one guess per run, though the game has a TARGETMOUSEOVER action that does exactly this.
- Run 7: the user reloaded mid-run (why: not known); the test judged the last of several clicks.

## What would have caught it before the run
- Reading every targeting action in Bindings_Camelot.xml before run 3 and probing them all in it.
- A click step that passes only on a click made with the right thing under the pointer, built in from the start.

## Changes made because of it
- Each click waits for the thing under the pointer, with a Ready button and no time limit before it: Dev/CursorDriverTest.lua:422 (AIM_READY).
- The first click on the thing is the one judged, each line timed: Dev/CursorDriverTest.lua:468.
- Engine rule saying to read the whole targeting section before giving a button a job: Tools/engine/rules/ui-frames.lua:913 (forever.mouselook.shift-click-targets).

## Run 9 (session run 10), qfe6c
- Two false FAILs: the mark was read for the verdict after the screenshot, seconds after the reading in the log. Change: judged on the logged reading (Dev/CursorDriverTest.lua, MarkAsk).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
