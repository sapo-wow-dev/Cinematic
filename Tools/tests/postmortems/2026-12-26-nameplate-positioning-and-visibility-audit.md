# Post-mortem: Nameplate positioning and visibility audit
Date: 2026-12-26. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/plate-stacking.md

## Runs (from the queue's history)
  run 1 q1155 platestack  | why first | answers: Q1 faded plates push, Q2 hidden ones push, Q3 a tiny stacking box stops it, Q4 the same in a fight, Q5 plates jump as a fight starts | forever DONE pass=21 fail=3 skip=0
  run 2 qd2af platestack  | why new-question | answers: Q8 what lifts a plate ~430 px in CineMode, Q9 one box size on every plate puts it right, Q1 to Q3 what an invisible plate does | forever DONE pass=3 fail=0 skip=1
  run 3 q3bfd platestack  | why next-build | answers: Q11 the mark's see-through 512 flash lifts plates, Q12 Quest Sense's light does, Q9 one box size puts it right, Q1 and Q2 an invisible plate pushes | forever DONE pass=18 fail=1 skip=0
  run 4 q7407 platestack  | why next-build | answers: Q13 a hidden box measures as nothing, Q14 Quest Sense's light with the fix, Q15 a box set in a fight is obeyed, Q5 plates jump as a fight starts | forever DONE pass=15 fail=0 skip=1  WASTED (user-redo)
  run 5 q666c platestack fight | why user-redo | answers: Q5 plates jump as a fight starts, Q15 a box set in a fight is obeyed and taken back | forever DONE pass=7 fail=6 skip=0

## What went wrong
- Run 1 chased invisible plates; the big lift was the quest mark's own flash (a texture with no size, 512 x 512). The player's "only with quest vision on" pointed at it.
- Run 2 never got past its wait: it wanted 4 plates, two of them bright, and didn't say so.
- Run 4's calm step answered its questions; its fight step was left for weaker mobs.
- Run 5 asked for stillness in a real fight: camera and mobs moved, 6 false FAILs, nothing measured. The report was out of a fight.

## What would have caught it before the run
- Run 1: listing every texture on the plate with its size, hidden or see-through, before blaming the plates.
- Run 2: a wait that says what it sees. Runs 4, 5: asking whether the player saw it in a fight at all.

## Changes made because of it
- .claude/skills/test/SKILL.md:158: never measure places on screen through a real fight; test where the player saw it.
- Dev/PlateClickTest.lua, StandThere / Look: the wait shows what it sees each second, with a Start now button.
- Tools/engine/rules/nameplates-units.lua, forever.plate.stacking-measures-all: see-through parts count, a texture with no size takes its file's.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
