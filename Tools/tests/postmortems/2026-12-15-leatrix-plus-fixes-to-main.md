# Post-mortem: Leatrix Plus fixes to main
Date: 2026-12-15. Runs: 5 (budget 3), 3 wasted. Ledger: Tools/tests/leatrix-plus.md

## Runs (from the queue's history)
  run 1 q52b5 leatrix  | why next-build | answers: Q1, Q4-Q10: XP bar hides/returns with rows (also CineMode); header hidden after CineMode, shown on hover; Glass header hides; bag buttons fade with it; no minimap button outlasts a really hidden map; player chain and class colors beside our Unit Frames look (shot) | forever DONE pass=63 fail=1 skip=0  WASTED (test-bug)
  run 2 q55a6 leatrix solo setup xp header back | why test-bug | answers: Q1 comes-back verdict; Q10 Leatrix player chain and class colors beside our Unit Frames look (shot) | forever DONE pass=20 fail=0 skip=0
  run 3 q542f addonkit Leatrix_Plus | why new-question | answers: which Leatrix_Plus frames on screen have no Cinematic row (the notes' list of what it draws) | forever DONE pass=9 fail=0 skip=20  WASTED (test-bug)
  run 4 q17ae addonkit Leatrix_Plus | why test-bug | answers: which Leatrix_Plus frames have no Cinematic row (probes + rows log, diff.py check) | forever DONE pass=14 fail=1 skip=20  WASTED (test-bug)
  run 5 q9359 addonkit Leatrix_Plus | why test-bug | answers: every frame of Leatrix_Plus on screen covered; no undeclared difference from the baseline | forever DONE pass=15 fail=0 skip=20

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- Run 3 (q542f): the addon kit's probes step asked Leatrix Plus's setup Reload inside itself; the run picked up at the NEXT step, so the probes never ran (9 pass, 20 skip, nothing to judge).
- Run 4 (q17ae): the probes ran, but the addon test's coverage check didn't know the XP bar rows that StatusBars.lua follows, so it called the bar and its fill NOT COVERED (14 differences were also undeclared, a normal first-run result).
- (The run 1 FAIL of the leatrix test was its own timing, read mid-fade; run 2 fixed that and asked the unit-frame question properly.)

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- Run 3: an offline case for a recipe that asks for a Reload inside a step (Tools/offline/addonkittest.lua had none; it fails with the fix removed). Any addon with such a recipe (Leatrix Plus is the first) would have hit it.
- Run 4: the coverage rule reading StatusBars' followed rows; a leatrixkit-style rehearsal doesn't run the addon test, so only a game run could show it.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Dev/AddonKitTest.lua (ProbesFor, before r:AddonReady): the probes are marked to run again in the step after a setup Reload, once (addonKitReadyAsked). Offline: Tools/offline/addonkittest.lua case 8.
- Dev/AddonTest.lua (Coverage, the theirRows check): frames in or under an addon's XP rows followed by StatusBars count as covered.
- Support/LeatrixPlus.lua: the 15 differences the kit sees are declared with ns.AddonKitExpect.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
