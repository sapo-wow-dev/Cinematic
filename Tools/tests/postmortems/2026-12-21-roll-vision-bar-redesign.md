# Post-mortem: Roll vision bar redesign
Date: 2026-12-21. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/roll-move-pill.md

## Runs (from the queue's history)
  run 1 q00d8 rolllook move editmode | why first | answers: Does the new rounded pill on the card outline draw, take clicks for each side, and close with Done; no Done in Edit Mode | forever DONE pass=7 fail=1 skip=0  WASTED (user-redo)
  run 2 q10e6 rolllook move editmode | why user-redo | answers: Does the new rounded pill on the card outline draw, take clicks for each side, and close with Done; no Done in Edit Mode | forever DONE pass=8 fail=0 skip=0
  run 3 qd68e rolllook editmode | why missed-state | answers: Why the active pill segment has no gold fill in Edit Mode: each fill piece's shown state, color and alpha, and the frames' layers, in Move and in Edit Mode | forever DONE pass=2 fail=0 skip=0
  run 4 q9a73 rolllook move editmode | why missed-state | answers: Are the pill's fill pieces right when Edit Mode's active segment shows no fill (move then editmode, as run 2) | forever DONE pass=8 fail=0 skip=0
  run 5 qdd3d rolllook move editmode | why next-build | answers: Does the active pill segment show its gold fill in Edit Mode and after, the others none, now that inactive segments hide their art instead of a clear color | forever DONE pass=8 fail=0 skip=0

## What went wrong
- Run 1 (q00d8): wasted. The user missed the drag in the Move step, so "dragged and kept" failed (user-redo).
- Runs 2 and 3: run 2 passed everything but its Edit Mode shot showed the active pill segment with gold lines and no fill, and the test had no check of it. Run 3's probe opened the pill in plain Move before Edit Mode, which hid the bug (a probe that didn't repeat the bad run's order).
- Run 4 reproduced it: the pick read gold at alpha 0, the old pick black at alpha 1 (a recolor while the pill was hidden kept the old alpha). Run 5 confirmed the fix.

## What would have caught it before the run
- Reading every shot of run 1 (not only the verdicts) already showed the missing fill; the Edit Mode step had a verdict for "no Done" but none for the look of the pick.
- A probe that repeats the bad run's order first: run 3 changed the order and passed by accident, which cost a run.
- Offline can't show it: the stand-in has no texture alpha behavior for a hidden frame.

## Changes made because of it
- Dev/RollLookTest.lua:328 PillProbe: the move step's pill is now checked from the fill pieces (shown, color, alpha) and layers, in Edit Mode first and plain Move after (:365, :373), with a shot of each; a fill gone wrong shows in the log beside the shot.
- Tools/engine/rules/ui-frames.lua (last entry, forever.frames.texture-recolor-while-hidden-keeps-alpha): a box recolored while hidden keeps its old alpha; do not use alpha 0 as the off state, hide the art. rulewalk 0 FAIL on both clients.
- Visions/RollWindow.lua Paint (the fix itself): off segments call ns.HideThemeSlice, the pick ns.RoundBox at alpha 1.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
