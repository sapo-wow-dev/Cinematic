# Post-mortem: Other quest trackers: same hover fade as EUI?
Date: 2026-12-17. Runs: 5 (budget 3), 3 wasted. Ledger: Tools/tests/questie-quest-hover.md

## Runs (from the queue's history)
  run 1 q1404 questiequesthover  | why first | answers: Q1: does Questie's click button take the mouse so the tracker fades under it | forever STOPPED pass=0 fail=1 skip=0  WASTED (stopped)
  run 2 q4ea9 questiequesthover  | why setup | answers: Q1: does Questie's click button take the mouse so the tracker fades under it | forever STOPPED pass=0 fail=1 skip=0  WASTED (stopped)
  run 3 qf288 questiequesthover  | why setup | answers: Q1: does Questie's click button take the mouse so the tracker fades under it | forever DONE pass=0 fail=0 skip=0  WASTED (test-bug)
  run 4 qe867 questiequesthover  | why test-bug | answers: Q1: does Questie's click button take the mouse so the tracker fades under it | forever DONE pass=1 fail=1 skip=0
  run 5 qca99 questiequesthover  | why confirm | answers: Q2: with the button as a stand-in, does the tracker stay hovered and up under it | forever DONE pass=2 fail=0 skip=0

## What went wrong
- Run 1 (q1404): the test listed only Questie in addons = {...}; QuestieDB and QuestieTrace, its data addons, were off for the character, so Questie errored at load and made no tracker.
- Run 2 (q4ea9): the tracker itself was off in the saved settings (trackerEnabled = false); the test waited 15 s for a frame never made. A ready recipe for Questie already existed (Dev/QuestieSupportTest.lua) and the test did not call it.
- Run 3 (qf288): the recipe's reload sat in the test's only step, so the queue counted the run done at the Reload and no hover step ran.

## What would have caught it before the run
- Run 1: reading Questie's .toc (OptionalDeps QuestieDB, QuestieTrace) and the scan's own output, which names them.
- Run 2: the preflight reading the saved settings on disk (WTF/.../Questie.lua showed trackerEnabled = false) and the existing ready recipe, as the memory rule on preflight says; I copied the EUI test's shape and skipped the addon-kit page.
- Run 3: nothing offline; a recipe that asks for a reload needs a step of its own before the real one.

## Changes made because of it
- Dev/QuestieQuestHoverTest.lua: addons = { "Questie", "QuestieDB", "QuestieTrace" } and a first step "ready" that calls r:AddonReady("Questie") before the hover step (the steps table, top of its steps list). That fixes this test only.
- Not built, needs the user's OK: the queue's add could refuse a test that lists an addon with a ready recipe but never calls r:AddonReady for it, and could read the addon's saved settings (the recipe's own ready() gate) before queueing. Would need a recipe field naming its saved-settings gate and a check in Tools/testqueue.py add.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause:
