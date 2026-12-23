# Post-mortem: Feature: crafting animations
Date: 2026-12-23. Runs: 19 (budget 3), 3 wasted, 2 avoidable. Ledger: Tools/tests/craft-vision.md

## Runs (from the queue's history)
  run 1 q6394 craftcast  | why first | answers: Which event marks a craft start/end; is the spell id readable; does C_TradeSkillUI.GetRecipeInfo know it (craft vs other cast); cast length | forever DONE pass=1 fail=4 skip=0  WASTED (test-bug)
  run 2 q28ab craftcast  | why test-bug | answers: Which event marks a craft start/end; is the spell id readable; does GetRecipeInfo know it; cast length | forever DONE pass=5 fail=0 skip=0
  run 3 q949f craftcast  | why next-build | answers: Do the eight looks draw on screen and look right in the game? Does a real craft start Craft Vision with the right look and end it? Does GetProfessionInfoByRecipeID read the profession on Forever? | forever DONE pass=5 fail=0 skip=0  WASTED (setup)
  run 4 qd71c craftcast  | why setup | answers: Do the eight looks draw and look right in the game? Does a real craft start Craft Vision with the right look and end it? Is the profession read on Forever? | forever DONE pass=5 fail=0 skip=0  WASTED (test-bug)
  run 5 q0c59 craftcast  | why test-bug | answers: Do the eight looks draw and look right in the game? Does a real craft start Craft Vision with the right look and end it? Is the profession read on Forever? | forever DONE pass=17 fail=0 skip=0
  run 6 q0a5a craftcast looks | why new-question | answers: Do the fixed Cooking, Enchanting, Inscription and Blacksmithing looks read well? Is Engineering's weld flash seen? | forever DONE pass=10 fail=0 skip=0
  run 7 qf2a8 craftcast looks | why new-question | answers: Do Inscription's glyphs now all show? (the weld flash and an interrupted craft stay open) | forever DONE pass=10 fail=0 skip=0
  run 8 q1d0e craftcast looks | why new-question | answers: Do Inscription's glyphs spread along the arc? (weld flash, interrupted craft, retail, zoom stay open) | forever DONE pass=10 fail=0 skip=0
  run 9 q6797 craftcast looks page craft | why new-question | answers: Leatherworking and First Aid looks; the page opens with a tick per profession; a real craft picks the right look | forever DONE pass=19 fail=0 skip=0
  run 10 q1c25 craftcast page | why missed-state | answers: the Look picker, Test/Stop, ticks and boxes show whole in the menu | forever DONE pass=2 fail=0 skip=0
  run 11 q7d61 craftcast looks | why confirm | answers: the new texture pieces load by path and read well; every look within the pool of 64 | forever DONE pass=10 fail=0 skip=0
  run 12 qcff9 craftcast looks | why new-question | answers: Engineering's spiral in the dial; the dust is a puff | forever DONE pass=10 fail=0 skip=0
  run 13 q2fd7 craftcast page | why confirm | answers: the page builds with an eye per profession and a Finish ring tick | forever DONE pass=4 fail=0 skip=0
  run 14 qc4c8 craftcast page | why missed-state | answers: the page reads like the mock; an eye plays in the picture; it sits at the hands | forever DONE pass=6 fail=0 skip=0
  run 15 q1e9d craftcast anims | why new-question | answers: SetFacing(0) faces us; the model has SetAnimation and HasAnimation; which ids exist | forever DONE pass=3 fail=0 skip=0
  run 16 q9ef5 craftcast poses | why new-question | answers: which of 24 ids is a crafting motion and whether it loops | forever DONE pass=1 fail=0 skip=0
  run 17 q4ace craftcast page | why next-build | answers: the effect sits on the hands in the front view; the pose plays with the look | forever DONE pass=6 fail=0 skip=0
  run 18 qb115 craftcast items | why new-question | answers: can a model of you drop its held items and keep the pose | forever DONE pass=2 fail=0 skip=0
  run 19 q0df5 craftcast page | why next-build | answers: no staff in the front view; effect on the hands at 0.4; the DressUpModel loads | forever DONE pass=6 fail=0 skip=0

## What went wrong (runs 9-19)
- Runs 10 and 14 were missed-state. Run 10 (page, the Look picker) and run 13 passed on counts and the page was then rejected by the user ("looks nothing like the mock"): the test counted ticks and eyes and shot only the top of the page, so it could not see a plain list against an approved mock. Run 14 was the rebuild.
- Runs 15 to 18 were four probes for one wish (a crafting pose). Run 15 shot 288 still poses (a still can't show a motion), run 16 shot the 24 candidates six times, and run 17 showed a staff raised across the face (the model's own gear), which run 18 answered. Run 15's 12 shots and run 16 together could have been one run, and the held items could have been in run 16 had the first probe shown a still of pose 133 with the player's gear.
- Runs 9, 11 and 12 (looks) were art checks: each answered one look question, as the user's feedback came in.

## What would have caught it before the run (runs 9-19)
- A page built from an approved mock gets a test that shoots the whole page (every card) and a rule: if a mock exists, the shot is compared with it before the user is asked to run.
- A probe for an animation: shoot the pose with the player's real gear and in motion (several shots) in the first run.

## What went wrong (runs 1-8)
- run 1 (q6394): the test waited on the first SUCCEEDED, an instant First Aid cast, before any craft (test-bug).
- runs 3 and 4 (q949f, qd71c): the edit that added the `looks` step and Craft Vision on to Dev/CraftCastProbeTest.lua never applied. A scripted replace matched nothing (the file's whitespace differed), I did not check, and queued twice. Both runs said "1 of 1 step(s)" and passed the OLD step, so nothing about the build was tested. The user reloaded and ran both times (setup / test-bug, mine).

## What would have caught it before the run (runs 1-8)
- A grep of the test file for the new step key right after the edit (a ten-second check) before queueing.
- The queue itself: the start line of a result says how many steps the loaded test had; the file on disk had more. That mismatch is detectable offline when the wait reads the result.

## Changes made because of it (runs 9-19)
- Dev/CraftCastProbeTest.lua:121 `poses` and :138 `items`: the pose probe shoots six times in motion, and the held-items probe settled the staff. The page step (`page`) now plays an eye and shoots it, so a plain list can't pass again.
- Memory compare-built-page-with-mock.md: the Craft Vision case, the page is compared with the mock before a run is asked for, and an animation probe uses real gear and several shots.

## Changes made because of it (runs 1-8)
- Tools/testqueue.py: `stale_note` and `run_stale` (after STEPS_LINE, above run_errors) and the call in `wait` (after the "log:" line): when a result's start line counts fewer steps than the test file has now, wait prints "STALE: the run loaded <test> with N step(s) but the file has M now ... /reload, then Run all, and queue again (--why setup)". Checked against the real q949f line (flagged), q0c59's (not), and a log with no start line (not); `testqueue.py selftest` still passes.
- Memory: after editing a test file, grep for the new step key before queueing (feedback note).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
