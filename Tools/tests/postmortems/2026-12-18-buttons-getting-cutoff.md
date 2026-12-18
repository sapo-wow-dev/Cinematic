# Post-mortem: Buttons getting cutoff
Date: 2026-12-18. Runs: 7 (budget 3), 1 wasted. Ledger: Tools/tests/small-box-edges.md

## Runs (from the queue's history)
  run 1 qace9 pilledge  | why first | answers: Are the four edge lines of the Now pill and the Zones buttons shown, and how thick in physical pixels; where do they sit off the pixel grid | forever DONE pass=1 fail=2 skip=0  WASTED (test-bug)
  run 2 q8c2b pilledge  | why test-bug | answers: Does the Now pill draw its top and bottom lines with exact 1 px ARTWORK lines | forever DONE pass=3 fail=0 skip=0
  run 3 q786c pilledge  | why new-question | answers: Does the Now pill draw its top and bottom lines once it has a width before it is dressed | forever DONE pass=3 fail=0 skip=0
  run 4 qe9c8 pilledge pill | why new-question | answers: the Now pill lines' layer, alpha, rect and anchors in game; whether they draw red and 4 px thick | forever DONE pass=0 fail=0 skip=0
  run 5 qb9dc pilledge pill | why new-question | answers: which thickness/alpha of the pill's top and bottom line draws in game | forever DONE pass=0 fail=0 skip=0
  run 6 q071e pilledge  | why confirm | answers: do all small boxes' four edge lines draw in the screenshots with 1.5 px lines (Tools/edgeshot.py) | forever DONE pass=3 fail=0 skip=0
  run 7 q8849 pilledge  | why new-question | answers: do unsnapped 1 px lines show on every small box (edgeshot.py), pill included, joined to the corners | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Run 1 (qace9) measured sizes only; its FAIL/PASS said nothing about whether a line is drawn. Runs 2 and 3 (q8c2b, q786c) passed on size while the Now pill's top and bottom were missing on screen: the verdict could not see the bug. Both tested guesses (PixelUtil, a width before the dress).
- Runs 4 and 5 (qe9c8, qb9dc) were the measurements that answered it: red 4 px lines draw (not covered), and a snapped line of one pixel is dropped; 1.5 draws. Run 6 (q071e) showed 1.5 px came out 2 px on the sides; run 7 (q8849) is the off-grid 1 px lines.
- Before them: the Menu Lab drew all four lines right while the game did not, and I took the lab as proof; its PixelUtil is empty, so one edit did nothing offline. I also called a fix working from a whole-window screenshot, not a zoom.

## What would have caught it before the run
- A verdict that reads the saved screenshot: the first run should have logged where each line must be and checked the png (now Tools/edgeshot.py), instead of trusting size.
- A lab check that a line has a size at all (the empty PixelUtil left them 0 high).
- Zooming every screenshot before reporting it (the user's rule, broken once).

## Changes made because of it
- Tools/edgeshot.py (new): reads a queue run's EDGE| lines (Dev/PillEdgeTest.lua, Measure) and the saved pngs; fails on a line not drawn. Run 7: 160 lines, 0 not drawn.
- Tools/style-lab/menu_dump.lua, the "edge:" block before the MENU_PROBE walk: a small box line shown with no size is a Menu Lab finding (proved by breaking Style/StyleThemes.lua PixelLine on purpose; restored).
- Style/StyleThemes.lua PixelLine / SmallBoxLines: the lines themselves, 1 px, off the pixel grid (ThemeNoSnap).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
