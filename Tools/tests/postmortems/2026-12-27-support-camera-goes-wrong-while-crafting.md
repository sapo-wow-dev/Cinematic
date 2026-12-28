# Post-mortem: Support: camera goes wrong while crafting
Date: 2026-12-27. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/craft-vision.md

## Runs (from the queue's history)
  run 1 q86e8 craftcast farcam | why first | answers: F1 an ask runs on as the zoom speed is raised; F2 the craft camera overruns from far out; F3 asking every frame lands; F4 the way back | forever DONE pass=18 fail=0 skip=0
  run 2 qcb4b craftcast farcam | why next-build | answers: G1-G5: stops at 4.2 left alone; comes back when shoved mid, settling and after; your scroll stays; the quest cam too; what a zoom ask costs | forever DONE pass=23 fail=0 skip=0
  run 3 q7deb craftcast farcam | why new-question | answers: G7: no stop on the way in, near 4.2 within 1.7 s, back where it began, still brought back when shoved | forever DONE pass=17 fail=3 skip=0  WASTED (test-bug)
  run 4 qdc1b craftcast farcam | why test-bug | answers: G9: with the lost share asked again, no stop in or out and back where it began from 38 yd; still brought back when shoved | forever DONE pass=20 fail=0 skip=0

## What went wrong
q7deb: the fix for the lost yards passed offline against a made-up loss (a fixed 0.02 an ask). The game loses a share of what's asked, more at speed, so the re-ask gave up in the fast stretch. It also ran while I was still changing the code: I told the user it was ready, then began the release audit's fixes.

## What would have caught it before the run
qcb4b's own log: asked against moved per tenth of a second shows the share. I read only the totals before building the stand-in.

## Changes made because of it
- Tools/offline/zoomland.lua, "asks landing short": the loss as measured ("share", "bursts"), both ways; fails on q7deb's code as the game did.
- Tools/engine/rules/camera-movement.lua: forever.camera.fast-zoom-asks-lose-a-share.
- Dev/CraftCastProbeTest.lua farcam: logs the zoom and what was asked each tenth of a second, in and back out.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
