# Post-mortem: Build: one Cinematic layout, Follow HUD opt-in
Date: 2026-12-13. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/follow-hud.md

## Runs (from the queue's history)
  run 1 q1ffb followtest page slide fight off | why first | answers: follow-hud.md Q1 the tab in game, Q2 the slide stops before the player frame's drawn edge on both shoulders and in a fight, Q3 each pick brings up only its own frame in a fight, Q4 off puts every setting and the game's display back | forever STOPPED pass=0 fail=1 skip=0  WASTED (stopped)
  run 2 q91fb followtest page slide fight off | why test-bug | answers: follow-hud.md Q1 the tab in game, Q2 the slide stops before the player frame's drawn edge on both shoulders and in a fight, Q3 each pick brings up only its own frame in a fight, Q4 off puts every setting and the game's display back | forever DONE pass=19 fail=1 skip=0
  run 3 q0e47 followtest slide fight | why missed-state | answers: follow-hud.md Q2 the HUD stops 4 short of the player frame in game, Q3 the player frame comes up with the fight, and how long it takes when picked mid-fight (late or misread) | forever DONE pass=11 fail=2 skip=1
  run 4 q77ff followtest slide fight | why next-build | answers: follow-hud.md Q2 the HUD stops 4 short of the player frame in game, Q3 yours stays up when the display is picked in a fight and the display is on after it, Q7 the display pick slides all the way | forever DONE pass=10 fail=0 skip=0

## What went wrong
- Run 1: the test needed no fight and quit because one was on, instead of waiting for its end.
- Run 2: the stop was tested at an offset where the HUD never reaches the player frame. One FAIL was the test's: `GetEffectiveAlpha() or 0` on a frame whose effective alpha is nil read it as hidden.
- Run 3: the new offset was still 9 units short of the player frame, which run 2's own edges showed. It did find the real bug: the display picked in a fight left no health on screen.

## What would have caught it before the run
- The bug: an offline pick made with InCombatLockdown on. followhud.lua only picked out of fights.
- The offset: run 2's log (72 clear at 145) and a subtraction.
- The misread: the rule on secret alphas, had it said what GetEffectiveAlpha answers.

## Changes made because of it
- Dev/FollowHudTest.lua `Begin`: each step waits for a fight to end, hands off.
- Tools/offline/followhud.lua part 9: every pick made in a fight, the fight ending, and changed or turned off meanwhile.
- Tools/offline/shoulderfollowmatrix.lua: `mine=unsaid` and `unsaid up`, a player frame whose effective alpha is nil.
- Tools/engine/rules/secrets-combat.lua `forever.alpha.effective-nil` (new): GetEffectiveAlpha answers nil on such a frame, so `or 0` is wrong.
- Proposed, not made (that session couldn't edit .claude): in the /test skill, step 3: "a check on a limit: work out from the last log's numbers that the setup goes past it" and "a settings choice that changes fight frames: pick it in the fight too, offline first".

## Cause
cause: missed-state
