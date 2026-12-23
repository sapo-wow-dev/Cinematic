# Post-mortem: Feature: crafting animations
Date: 2026-12-23. Runs: 8 (budget 3), 3 wasted. Ledger: Tools/tests/craft-vision.md

## Runs (from the queue's history)
  run 1 q6394 craftcast  | why first | answers: Which event marks a craft start/end; is the spell id readable; does C_TradeSkillUI.GetRecipeInfo know it (craft vs other cast); cast length | forever DONE pass=1 fail=4 skip=0  WASTED (test-bug)
  run 2 q28ab craftcast  | why test-bug | answers: Which event marks a craft start/end; is the spell id readable; does GetRecipeInfo know it; cast length | forever DONE pass=5 fail=0 skip=0
  run 3 q949f craftcast  | why next-build | answers: Do the eight looks draw on screen and look right in the game? Does a real craft start Craft Vision with the right look and end it? Does GetProfessionInfoByRecipeID read the profession on Forever? | forever DONE pass=5 fail=0 skip=0  WASTED (setup)
  run 4 qd71c craftcast  | why setup | answers: Do the eight looks draw and look right in the game? Does a real craft start Craft Vision with the right look and end it? Is the profession read on Forever? | forever DONE pass=5 fail=0 skip=0  WASTED (test-bug)
  run 5 q0c59 craftcast  | why test-bug | answers: Do the eight looks draw and look right in the game? Does a real craft start Craft Vision with the right look and end it? Is the profession read on Forever? | forever DONE pass=17 fail=0 skip=0
  run 6 q0a5a craftcast looks | why new-question | answers: Do the fixed Cooking, Enchanting, Inscription and Blacksmithing looks read well? Is Engineering's weld flash seen? | forever DONE pass=10 fail=0 skip=0
  run 7 qf2a8 craftcast looks | why new-question | answers: Do Inscription's glyphs now all show? (the weld flash and an interrupted craft stay open) | forever DONE pass=10 fail=0 skip=0
  run 8 q1d0e craftcast looks | why new-question | answers: Do Inscription's glyphs spread along the arc? (weld flash, interrupted craft, retail, zoom stay open) | forever DONE pass=10 fail=0 skip=0

## What went wrong
- run 1 (q6394): the test waited on the first SUCCEEDED, an instant First Aid cast, before any craft (test-bug).
- runs 3 and 4 (q949f, qd71c): the edit that added the `looks` step and Craft Vision on to Dev/CraftCastProbeTest.lua never applied. A scripted replace matched nothing (the file's whitespace differed), I did not check, and queued twice. Both runs said "1 of 1 step(s)" and passed the OLD step, so nothing about the build was tested. The user reloaded and ran both times (setup / test-bug, mine).

## What would have caught it before the run
- A grep of the test file for the new step key right after the edit (a ten-second check) before queueing.
- The queue itself: the start line of a result says how many steps the loaded test had; the file on disk had more. That mismatch is detectable offline when the wait reads the result.

## Changes made because of it
- Tools/testqueue.py: `stale_note` and `run_stale` (after STEPS_LINE, above run_errors) and the call in `wait` (after the "log:" line): when a result's start line counts fewer steps than the test file has now, wait prints "STALE: the run loaded <test> with N step(s) but the file has M now ... /reload, then Run all, and queue again (--why setup)". Checked against the real q949f line (flagged), q0c59's (not), and a log with no start line (not); `testqueue.py selftest` still passes.
- Memory: after editing a test file, grep for the new step key before queueing (feedback note).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
