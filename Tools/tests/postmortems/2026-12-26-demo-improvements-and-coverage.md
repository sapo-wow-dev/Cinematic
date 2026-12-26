# Post-mortem: Demo improvements and coverage
Date: 2026-12-26. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/overview-page.md

## Runs (from the queue's history)
  run 1 qef78 overview interfacedemos | why first | answers: Q21: on real frames, does each moment show its own frames and fade the page's others, and is the pointer on a frame? As cards: whole, under the notice, models drawn, easy to read? Do Mouseover, Cooldown Manager and Addons play or say why not? All back after, no setting changed? | forever DONE pass=182 fail=15 skip=0; retail DONE pass=161 fail=17 skip=0
  run 2 q8af6 overview interfacefixes | why next-build | answers: Q21: do the fixes show in game (no empty screen called Shown, pointer on the chat and quest text, numbers alone)? Which frames stay up after a demo, at what level, and what the frames pass says? | forever DONE pass=100 fail=0 skip=0; retail DONE pass=93 fail=0 skip=0
  run 3 q0144 overview interfaceafter | why next-build | answers: Q21: after the Action Bars and Buffs demos, is everything they brought up gone again within 3 seconds? | forever DONE pass=23 fail=0 skip=0; retail DONE pass=23 fail=0 skip=0

## What went wrong
Run 1's fails were mostly the test's: it read frames 1.3 s into a fade that takes longer, and counted the kit's own saved key.
Its checks passed on empty screens called "Shown" (Timers, Menus & Info, Gamepad): only the shots showed it.
Run 3 was needed as run 2 found why frames stayed up after a demo.

## What would have caught it before the run
The frames left up: framesdirty.lua, had it played a preview. A second play with the first's event: offline, by playing twice.
Empty game frames: not offline, the stand-in has no such frames.

## Changes made because of it
Tools/offline/framesdirty.lua:116: a preview comes and goes, old code against new (fails without the Frames.lua fix).
Tools/offline/interfacedemos.lua: every demo played twice, the same moments; empty frames play the picture.
Dev/OverviewPageTest.lua:171: what a demo brought up must be gone 3 s after it; levels are read from ours, after the fade.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
