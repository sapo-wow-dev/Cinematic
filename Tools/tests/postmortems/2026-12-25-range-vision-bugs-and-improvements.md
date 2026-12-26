# Post-mortem: Range vision bugs and improvements
Date: 2026-12-25. Runs: 8 (budget 3), 1 wasted. Ledger: Tools/tests/range-vision-page.md, Tools/tests/name-icons.md, Tools/tests/range-items.md

## Runs (from the queue's history)
  run 1 q05f4 rangeitems  | why first | answers: Q1-Q8 on Forever: items that answer per yards, calm and in a fight, cost, before their data loads, swipe in a fight, art in the client | forever DONE pass=12 fail=0 skip=0
  run 2 q84a9 rangeitems  | why new-question | answers: Q1-Q8 on retail: items that answer per yards, calm and in a fight, cost, swipe in a fight, art in the client | retail DONE pass=12 fail=0 skip=0
  run 3 qc80e namestylepage views controls icons | why next-build | answers: Q3 icons right beside a real name at 100% and 150%; Q4 retail friendly players outside a dungeon; Q5 the Icons views and nine-row pages fit in real letters | forever DONE pass=9 fail=0 skip=0; retail DONE pass=9 fail=0 skip=0
  run 4 q0997 namestylepage icons | why new-question | answers: Q3 the band round icons and name at the right size, near and far names, measured and in a shot | forever DONE pass=3 fail=0 skip=0; retail DONE pass=3 fail=0 skip=0
  run 5 q1a6a rangehint onepage newlooks walkin | why next-build | forever DONE pass=22; retail DONE pass=22  WASTED (test-bug)
  run 6 q8596 rangehint onepage newlooks | why test-bug | forever DONE pass=31; retail DONE pass=31
  run 7 q3dd3 rangehint spots | why next-build | forever DONE pass=23; retail DONE pass=23
  run 8 qce10 rangehint nameinbar | why missed-state | retail DONE pass=3

## What went wrong
Run 8 was avoidable: the retail height fix after run 6 asked the plate's name for its point, which the game refuses. The rule (forever.plate.name-restricted) was two months old and not looked up; the fix was committed (273fb1e9) as checked.
Two features in one session (the range probe, runs 1-2, one a client; name icons, runs 3-4). Run 4 was avoidable: run 3 passed every check while its shot showed the band on Forever a third too short.
Runs 5 and 6, Range Vision's page and looks: run 5 passed every check while its shots showed no vignette, dotted Cone and brackets, marks on the enemy's name and, on retail, an empty Beacon. It asked whether a look was wanted, not whether it was drawn; its picture shots were in range and Claws was missed by timing. Run 6's fix lifted the marks too far where the name is inside the bar (retail), seen in its shots only.

## What would have caught it before the run
known.py on GetPoint and the plate's name before writing the fix. A stand-in that refuses as the game does: ours answered, so the check passed a fix that could never work.
The offline stand-in gave every text a scale of 1. A text with a scale of its own, as Forever's near names have (PlateParts' own comment said 0.66), would have shown it. And run 3 took a shot of the band with no verdict on it.
A verdict on the drawn piece (shown, alpha, size, art) for each look; the retail art list, for Beacon; both name places offline.

## Changes made because of it
- Tools/offline/rangemotion.lua:391: the plate's name refuses every place read, as in the game, and is never asked.
- Tools/engine/rules/nameplates-units.lua: retail.plate.name-inside-bar-setting, the way that works.
- Dev/RangeHintTest.lua, step nameinbar: the lift judged in numbers; before, only a shot showed it.
- Dev/RangeHintTest.lua:5536: the vignette's real piece on screen, and its breath layer's state logged.
- Dev/RangeHintTest.lua:5528: the beacon really drawn, with art.
- Dev/RangeHintTest.lua:5569: Claws sampled through its swipe and shot in the middle of it.
- Tools/offline/rangemotion.lua:296: marks over a name above the bar and inside it, and with its place unreadable.
- Dev/NameStylePageTest.lua:505: every band measured against its name and icons.
- Tools/offline/nameicons.lua:150: texts with their own scale, and a plate grown under them.
- Tools/engine/rules/nameplates-units.lua:1795: the game fact.
- Plates/PlateParts.lua:1210: the one place that says how big a plate's text is drawn.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
