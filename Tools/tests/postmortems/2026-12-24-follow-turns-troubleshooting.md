# Post-mortem: Follow Turns troubleshooting
Date: 2026-12-24. Runs: 12 (budget 3), 6 wasted. Ledger: Tools/tests/followturns.md

## Runs (from the queue's history)
  run 1 q6a70 followturns  | why first | answers: Why the glide does nothing: which gate is shut, or does the view hold and glide | forever DONE pass=1 fail=7 skip=0  WASTED (test-bug)
  run 2 q707d followturns  | why test-bug | answers: Why the glide does nothing: does the script follower arm, hold and glide after one turn on a settled camera | forever CANCELLED by you  WASTED (user-redo)
  run 3 qf2a5 followturns  | why user-redo | answers: Why the glide does nothing: does the script follower arm, hold and glide after one turn on a settled camera | forever DONE pass=9 fail=2 skip=0
  run 4 qfc91 followturns  | why next-build | answers: Q4 holds and glides standing in the real game; Q5 orbit wakes on the key; Q6 chip | forever DONE pass=5 fail=0 skip=0
  run 5 qf2e9 followturns  | why next-build | answers: Q4 still holds and glides back standing, with the new tail and drift count | forever DONE pass=5 fail=0 skip=0
  run 6 q877d followturns gates recenter | why next-build | answers: Recenter key glides the held view at once; the tab's picture shows the view on the right side | forever DONE pass=4 fail=0 skip=0  WASTED (user-redo)
  run 7 q5c37 followturns recenterfree | why user-redo | answers: Does the Recenter key swing a view we did not follow (RunBinding path) | forever DONE pass=2 fail=2 skip=0  WASTED (test-bug)
  run 8 q722f followturns recenterfree | why test-bug | answers: Does the Recenter key swing a view we did not follow | forever DONE pass=3 fail=0 skip=0  WASTED (user-redo)
  run 9 q7806 followturns recenter recenterfree | why user-redo | answers: Does the Recenter key swing the view after a key turn and after a game turn, and log its state | forever DONE pass=3 fail=1 skip=0
  run 10 qfe26 followturns shots | why missed-state | answers: Does the swing put the view back behind you (compare shots 1 and 4); what do the cvars read mid swing | forever DONE pass=0 fail=0 skip=0  WASTED (test-bug)
  run 11 q4b14 followturns shots | why test-bug | answers: Does the swing move the view back behind you (shots 1 vs 4) | forever DONE pass=0 fail=0 skip=0
  run 12 q23eb followturns shots | why next-build | answers: Does ResetView/SetView put the view back behind you (shots 1 vs 3 and 4) | forever DONE pass=0 fail=0 skip=0

## What went wrong
- Runs 1-5 (first part, closed by the earlier post-mortem 2026-12-23-follow-turns-troubleshooting.md): test bug in run 1, a cancelled run 2, then Q4/Q5 settled.
- Run 6: passed, but it only proved OUR tracked-offset path (a key turn we follow). The user's key did nothing, so it was redone.
- Run 7 (q5c37): the test called RunBinding, which the game blocks for addons (ADDON_ACTION_FORBIDDEN). Test bug.
- Run 8 (q722f): 3/3 PASS but only read cvars (swing on/off). Nothing checked the view moved. Redone by the user.
- Run 9 (q7806): my timing (swing lasts 4 s, I waited 3.5 s). Test bug.
- Run 10 (qfe26): shot 1 was in front of the character, so the baseline was wrong. Test bug.
- Run 11 (q4b14): the shots finally showed the truth: the game's follow swing does not move a standing camera.
- Run 12 (q23eb): ResetView(5) + SetView(5) (as /cine behind) puts the view back behind you in under 1.5 s.
- I diagnosed the failure twice from code reading ("tracked offset", "Show in gate") and was told "still does nothing" both times.

## What would have caught it before the run
- `known.py ResetView SetView CenterCamera` before the plan: rule forever.camera.follow-standing-noop already said the swing fails standing still, and /cine behind already had the working recipe. Runs 6 to 12 would not have happened.
- A screenshot step in the very first Recenter run (the user can only see the view), instead of cvar reads that passed while the view did not move.
- The stand-in sim does not model the game's swing, so every offline check passed (181 of 181) while the key did nothing. Only a shot of the real view can tell.

## Changes made because of it
- Skill line: .claude/skills/test/SKILL.md:58 (known.py for every game call a camera plan stands on, with this case).
- Engine rule: Tools/engine/rules/camera-movement.lua:237 (forever.camera.follow-standing-noop: fails list names ns.ScriptCenterCamera, proof adds run q4b14).
- Test: Dev/FollowTurnsTest.lua:290 (step `shots`: shots before, turned 90, and after the key; the way to see what the user sees). Step `recenterfree` waits 2.2 s for the blend end.
- Product: Camera/FollowTurns.lua (ns.ViewBehind) and Camera/Camera.lua (ns.FollowRecenter) use the saved-view recipe.
- Not built, and what it would need: a queue check that warns when a camera feature's first run has no shot step. It would need a way to tell a "camera" test from the kit's step list (a `camera = true` flag in Define); not worth it for one case.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state (a game fact the rules already held, not looked up first), plus test-bug in runs 7, 9 and 10
