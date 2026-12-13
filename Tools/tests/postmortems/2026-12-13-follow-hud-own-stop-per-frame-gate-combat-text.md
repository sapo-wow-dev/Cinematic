# Post-mortem: Follow HUD: own stop per frame, gate combat text
Date: 2026-12-13. Runs: 6 (budget 3), 1 wasted. Ledger: Tools/tests/follow-hud.md

## Runs (from the queue's history)
  run 1 qbccb followtest cast | why first | answers: Q10: in game on Modern, does each frame stop on its own (cast bar as far as you, swing timer at your player frame), and is the cast bar at its place from a cast's first frame | forever DONE pass=4 fail=1 skip=0
  run 2 q757b followtest cast | why next-build | answers: Q10: is the cast bar at its place from a cast's first frame now, and what moved it on qbccb's last frame | forever DONE pass=6 fail=0 skip=0
  run 3 q6e45 followtest slide beside chain | why next-build | answers: Q17 the hidden bar's place from the stack; Q18 a bar hung on the display; Q19 the left shoulder | forever DONE pass=24 fail=1 skip=0
  run 4 q0329 followtest slide beside chain combattext | why next-build | answers: Q17 and Q18 on retail; Q19 the stops and the combat text code on retail | retail STOPPED pass=15 fail=1 skip=0  WASTED (stopped)
  run 5 q92c2 followtest chain combattext | why test-bug | answers: Q18 on retail: a bar hung on the display; Q19 the combat text code on retail | retail DONE pass=14 fail=0 skip=0
  run 6 q12bb followtest slide | why user-redo | answers: Q20: what kept the HUD's stop in q6e45 | forever DONE pass=6 fail=0 skip=0

## What went wrong
- Run 1 (qbccb): a real fault, the cast bar gliding to its stop: the offline scenes had no Vertical offset drop, which the player has on.
- Run 4 (q0329, wasted): chain stopped on its setup. One Require held five conditions, so the log didn't say which wasn't so. Still not known; it didn't come back in run 5.
- Run 3 (q6e45): one FAIL was the test's (run 6, q12bb, logged it): it expected the whole slide with your player frame down in fights, though a mana user's frame on Forever is kept up by a secret the game sets its alpha from, and the stop counts it on purpose. The log didn't say what set the alpha.

## What would have caught it before the run
- Run 4: the steps run one after the other offline, and one condition per Require.
- Run 3: reading drive.side.HiddenByUs against what the step expects, and a character with mana instead of a druid's pick that turned the frame's Keep up off.

## Changes made because of it
- Tools/offline/followhudsteps.lua (new): the steps run whole offline, one after the other, with the cast still going and with the bar left up, each made to fail.
- Dev/FollowHudTest.lua `CastOver` and chain's setup: one Require per condition, every state logged, put right by the test if it isn't so.
- Dev/FollowHudTest.lua slide: logs what sets your frame's alpha, and expects the stop where the game sets it.
- Tools/offline/shoulderfollowmatrix.lua: the dropped layout, the stack, the chains, and `mine=unsaid game`.
- Tools/engine/rules/ui-frames.lua `all.castbar.top-of-stack` (new).

## Cause
cause: test-bug
