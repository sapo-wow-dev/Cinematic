# Post-mortem: Distance preview option
Date: 2026-12-27. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/show-one-page.md

## Runs (from the queue's history)
  run 1 q596f showpages distance | why first | answers: Q20: the 3D bodies get smaller in place with each step, four buttons fit, a click's cost | forever DONE pass=14 fail=0 skip=0  WASTED (test-bug)
  run 2 q00a9 showpages distance | why test-bug | answers: Q20: whole bodies at 20 and 40 yd, the title clear of the innkeeper's face | forever DONE pass=14 fail=0 skip=0
  run 3 qe3bf showpages distance gnoll | why new-question | answers: Q21: its moves at rest whole in the new frame, the same size as in the old; the page with it | forever DONE pass=26 fail=0 skip=0
  run 4 q13e7 showpages distance gnoll | why next-build | answers: Q21: the gnoll whole crouched and standing, its feet on its ring, clear of its name while crouched | forever DONE pass=26 fail=0 skip=0

## What went wrong
- Run 1: 14 passes with every head cut off. The test read the model's frame height, which is what the code had just set, and not the body in it. Only the shots showed it.
- Run 3: avoidable. SetCamDistanceScale(2) keeps your own character's size (Follow Turns); a gnoll came out 1.3 times as big and beside its ring.

- Run 6 (q31e7; Horde people): its never met NPCs were a real question, answered. The troll's hair was not: run 5 (q602f) lined the candidates up in the page's own frame, which cut her, so her real height was unknown and her new frame was a guess.

## What would have caught it before the run
- Run 1: a probe of how a body follows its frame, in the first run, with the old size and the new side by side.
- Run 3: queueing the side by side step alone first, or measuring the poses in the shots we already had. The measuring, once done, gave the answer of run 4 with no new game call.

- Run 6: candidates shown in a frame with room to spare first, and their height measured there.

## Changes made because of it
- Tools/engine/rules/ui-frames.lua:3607: a body is sized by its frame's diagonal; a lower frame alone, and the camera call for a creature, are under fails.
- Dev/ShowPagesTest.lua:555: a frame that changes shape fails the step.
- Dev/ShowPagesTest.lua:576: the gnoll step shows every move at rest at once, first frame over new, on a ground line: no waiting for a move.
- Tools/offline/platesclearer.lua:267: the frame's shape pinned offline.

- Tools/engine/rules/ui-frames.lua: forever.playermodel.setcreature-asks-twice. UI/ShowHeads.lua: the tauren, whole and measured in run 5's shots, in place of the troll.

## Cause
cause: game-fact
