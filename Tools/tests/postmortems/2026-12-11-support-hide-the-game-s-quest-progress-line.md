# Post-mortem: Support: hide the game's quest progress line
Date: 2026-12-11. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/card-line-own.md

## Runs (from the queue's history)
  run 1 q244d cardevents 20 | why first | answers: Q1 lines readable at once, Q2 one blanked alone, Q3 error then count, Q4 Error messages card | forever DONE pass=5 fail=5 skip=0
  run 2 q63db zonecard 13 | why new-question | answers: Q5 Discovered after another line | forever DONE pass=2 fail=1 skip=0
  run 3 q91d1 cardevents 20 | why next-build | answers: Q2 one line blanked alone stays gone, Q3 error then count, Q4 Error messages card, Q6 which frame a line is up in, Q7 backup ways | forever DONE pass=10 fail=2 skip=0
  run 4 qa603 zonecard 13 | why next-build | answers: Q5 Discovered after another line | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Runs 1 and 2: the build read the game's line the moment it was written; the game puts it up a frame later, so nothing was found and the yellow line stayed. The test read it the same way.
- Run 3: the build worked (10 PASS); 2 FAILs were the step's own, 5 lines written on a frame that holds 3.

## What would have caught it before the run
Nothing offline: the stand-in had lines up at once, as I assumed. The assumption was written down as a question (Q1) but the build rested on one answer only. A build that looked each frame until the line was up would have passed in run 1. The frame's size (60 high, 3 lines) was in UIErrorsFrame.xml.

## Changes made because of it
- .claude/skills/test/SKILL.md:132: a fix resting on the game's timing can't be proven on a stand-in; watch every frame in run 1 and build for either answer.
- Tools/engine/rules/ui-frames.lua: forever.uierrors.line-up-next-frame (a line is up a frame later, 3 lines at most).
- Tools/offline/cardlineclearmatrix.lua, cardlinetake.lua, cardlinestep.lua: their game frame puts lines up a frame late (cardlinestep's holds 3).

## Cause
cause: game-fact