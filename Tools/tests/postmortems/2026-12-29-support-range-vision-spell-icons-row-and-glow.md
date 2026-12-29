# Post-mortem: Support: Range Vision spell icons row and glow
Date: 2026-12-29. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/range-vision-page.md

## Runs (from the queue's history)
  run 1 qa494 rangehint spotsliders iconrow | why first | answers: P21: do three icons share the border and background, evenly spaced, centered, and slide together as one goes; P22: does Flash in range off stop the glow, and does the box step the slider 0.1% | forever DONE pass=16 fail=0 skip=0  WASTED (test-bug)
  run 2 qd779 rangehint iconrow | why test-bug | answers: P21: how the row looks in the world, the window stood over it last time; P23: does the page's picture draw all three icons as big | forever DONE pass=14 fail=0 skip=0
  run 3 qc424 rangehint spotsliders iconpick | why next-build | answers: P25 the page's controls draw clear of each other, P26 each real icon has its own look in one centered row, P27 the mark is on the pixel the page says | forever DONE pass=28 fail=0 skip=0
  run 4 q69cc rangehint iconpick | why next-build | answers: P28 the picture draws every border side and whole icons, the Look tab has no scroll bar, the spell's name is whole | forever DONE pass=20 fail=0 skip=0
  run 5 qf62f rangehint iconpick | why next-build | answers: P31 every border side drawn in the picture, no scroll bar on the Look tab | forever DONE pass=22 fail=0 skip=0

## What went wrong
- Run 1 (wasted): the settings window stood over the real icons in the shot.
- Run 4 found the round border and the outside line right, but two of run 3's page fixes had not worked: a gold side still gone in
  the picture (I blamed the pixel snapping without measuring the shot), and a scroll bar on the Look tab though all fits.
- Run 5 only confirmed those two.

## What would have caught it before the run
- Counting pixels in run 3's shot: scale 0.45 on 1440 pixels makes a line of 1 only 0.84 of a pixel. No run needed for the cause.
- The offline fit check passed with next to nothing to spare; the game's texts are a little taller than the stand-in's.

## Changes made because of it
- Engine rule forever.frame.line-under-a-pixel-vanishes (Tools/engine/rules/ui-frames.lua, the last one).
- Tools/offline/rangehintstyle.lua:280: a line is at least a pixel, for screens 720 to 2160 tall at four scales.
- Tools/offline/rangepage.lua:525: each tab needs 10 to spare, not just no scrolling.
- Dev/RangeHintTest.lua, iconpick: measures the scroll range and the thinnest line itself, not only in the shot.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state

## Runs q02ce and q759e (the even gaps)
- q02ce, wasted halfway: the step called GetRight on a nameplate's icon, which the game refuses. forever.plate.* in
  Tools/engine/rules/nameplates-units.lua already said so. Its shots still answered most of it.
- Earlier runs passed gaps that looked uneven: they compared units, not the pixels drawn. Steps on gaps now round each edge to a
  pixel (icongaps in Dev/RangeHintTest.lua), and range-gap-pixels does it offline.
- Next time: known.py for each measure on a nameplate before the step is written; count the shot's pixels there.
