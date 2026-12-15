# Post-mortem: Respect Blizzard: plate/name logic fix
Date: 2026-12-15. Runs: 2 (budget 3), 1 wasted. Ledger: Tools/tests/names-without-nameplates.md

## Runs (from the queue's history)
  run 1 qce15 namesalone truth | why new-question | answers: what the game draws for plate off + name on with CineMode off; what we draw in the four plate x name combos, boxes ticked and unticked; what UnitNameFocused 0 vs 1 does | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 2 q7cea namesalone truth | why test-bug | answers: on the built code: plate on shows the bar; plate off + name on shows the name alone with no bar; both off shows nothing; UnitNameFocused 1 changes nothing, with a close mob | forever DONE pass=4 fail=1 skip=0

## What went wrong
Run 1 (qce15): the step's closing verdict "every setup read (9 of 10)" counted a missing plate as an unread setup; a missing plate was a finding. The run still answered everything (the mob was far, so its names needed zooming). Run q211c (replaced by q7cea before it finished): the step waited forever because ns.UnitWithinYards(20) answered false for a boar 8 yd away (it asks the nearest spell's range ring). Run 2 (q7cea): all four ticked verdicts passed; the closing verdict failed because another player killed the boar after 4 setups (the target gone).

## What would have caught it before the run
Reading ns.UnitWithinYards before using it (its ring is a spell's range, not a gauge). A closing "every setup read" verdict that can't fail from the world alone: if the target dies or leaves, skip.

## Changes made because of it
Dev/NamesAloneTest.lua, step truth: the closing count verdict is now a Skip when the target is gone before all 10 setups (so the world can't fail the step), and the distance gate on the ask is removed (the prompt asks for a close mob). The offline rehearsal Tools/offline/namesalonekit.lua still pins 72 verdicts on both clients.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
