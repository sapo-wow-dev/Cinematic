# Post-mortem: Feature: Range distance clear of debuffs
Date: 2026-12-28. Runs: 5 (budget 3), 0 wasted. Ledger: Tools/tests/range-vision-page.md

## Runs (from the queue's history)
  run 1 q65c2 rangehint twoicons | why first | answers: P13: second Under you icon as big as the first with a gap, at 150% and 300%. P14: may our text hang on the game's debuff row, in a fight too, and does it move up when a debuff lands | forever DONE pass=9 fail=1 skip=0
  run 2 q5f2d rangehint twoicons | why next-build | answers: P14: does the text ride up on debuffs. P15: no question mark on target drop. P16: both icons flash, nothing left after. P17: does a stopped burst stay on screen the old way | forever DONE pass=14 fail=0 skip=0
  run 3 q9251 rangehint platerows | why next-build | answers: P18: Above over the debuffs, Right past crowd control, Left past the marker, elite mark and buffs, and the bar as before with none up | forever DONE pass=4 fail=1 skip=0
  run 4 q0c35 rangehint platerows | why next-build | answers: P18: Above moves over the debuffs by itself in your layout and the game's, Right goes past crowd control, Left past the buffs | forever DONE pass=6 fail=0 skip=0
  run 5 q508f rangehint auditfixes | why next-build | answers: P20: the audit's 14 fixes | forever DONE pass=14 fail=1 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- Run 1: the test asked a texture for GetEffectiveAlpha (frames only), so the question mark went unanswered; its text stayed on the first target's plate.
- Run 3: Above ignored the debuffs with Name in bar on: they hang on `healthBar`, the code knew `health` and `name`.
- Run 5: the step turned the Layout tab on but not Nameplates' style over it, so its layout never applied and fix 6 went unjudged.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- Run 1: a stand-in texture without GetEffectiveAlpha, offline.
- Run 3: reading the user's saved plateLayoutData before queueing, or every `to` the pages write.
- Run 5: asking ns.PlateLayoutActive() in the replay, with the user's own saved switches.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Tools/offline/rangeplaterows.lua:167: fails on any part the plate pages hang somewhere Range Vision's marks don't know; line 125: the user's own debuffs setting.
- Dev/RangeHintTest.lua:5984: platerows runs the user's layout and the game's in one go.
- Tools/errors/known.lua: rangehint-test-texture-effectivealpha.
- Dev/RangeHintTest.lua:6057: the step asks whether the layout applies first; Tools/offline/rangelayoutreal.lua proves it through the tab's own code, every switch over it on.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
