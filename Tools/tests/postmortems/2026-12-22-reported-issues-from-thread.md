# Post-mortem: Reported issues from thread
Date: 2026-12-22. Runs: 8 (budget 3), 4 wasted. Ledger: Tools/tests/sticky-hidden-preview.md

## Runs (from the queue's history)
  run 1 q917b stylestudio stickyhidden | why first | answers: does the sticky pin still hold a preview its page hid (Papyrus fold preview bug) | forever DONE pass=0 fail=0 skip=1  WASTED (all-skip)
  run 2 qfd4a stylestudio stickyhidden | why test-bug | answers: does the sticky pin still hold a preview its page hid (Papyrus fold preview bug) | forever DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 3 q05e3 stylestudio stickyhidden | why test-bug | answers: does the pass hold with the page scrolled past the hidden preview's spot | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 4 q3afc stylestudio stickyhidden | why test-bug | answers: does the page scroll past the hidden preview's spot, and is nothing held then, folded and unfolded | forever DONE pass=4 fail=0 skip=0
  run 5 q2298 stylestudio sticky | why new-question | answers: does the IsShown condition break holding a shown preview on any Style page | forever DONE pass=109 fail=1 skip=0
  run 6 q4b75 stylestudio sticky | why missed-state | answers: why Name Style's back-on-its-page check failed (parent, or top off its spot) and whether the IsShown change caused it | forever DONE pass=109 fail=1 skip=0  WASTED (test-bug)
  run 7 q42fd stylestudio sticky | why test-bug | answers: does sticky pass in full with the corrected back-on-its-page check | forever DONE pass=110 fail=0 skip=0
  run 8 q998c rangehint  | why new-question | answers: does any rangehint step break with the 0.25 s confirm on an in-range place told out | forever DONE pass=326 fail=11 skip=3

## What went wrong
- Run 1 (all-skip): `stickyhidden` asked for the lazy look picker before it opened the Range Hint Style page.
- Run 2: passed 2/2, but nothing showed the page had scrolled past the hidden preview's spot, so it proved nothing.
- Run 3: the picker was still nil 0.5 s after opening the page; the step needed to poll up to 3 s.
- Run 6: `sticky` "Name Style: back on its page" checked parent == home; the preview returns to the tab frame it was adopted onto. The test's assumption was wrong, not the fix.
- Run 8 (avoidable): queued all 25 `rangehint` steps to see whether the 0.25 s confirm broke any. Only the steps that flip an answer from in to out needed it. The user skipped two ("we dont need to retest everything") and 11 fails came from unrelated steps (style-page layout, lazy first page open, click-on-target detection), which cost reading time and proved nothing about the confirm.

## What would have caught it before the run
- Runs 1-3, 6: the step's own preconditions (lazy page body, parent frame) were readable in Style/StylePages.lua before queueing. A one-line precondition verdict (scroll, range, spot height) in the first version would have made run 2 count.
- Run 8: the offline rangeblipmatrix and the other range offline tests already covered the confirm. The in-game run should have been picked steps only (`rangehint <step keys>`), chosen by grepping Dev/RangeHintTest.lua for `Fake(false` / `reachForTest` (27 lines).

## Changes made because of it
Tools/testqueue.py:499 `whole_problem`, called from `add` at :1529, flag `--whole-why`. A re-run (why test-bug, setup, missed-state, new-question or confirm) of a test with more than 12 steps that names no steps (or says "full") is refused: name the steps the change touches, or say why all are needed with --whole-why "...". Run 1, next-build, user-redo, picked steps and short tests are untouched. Selftest "whole" at :1189 (passes, along with the rest).
Runs 1-3 and 6 were this session's own step bugs (Dev/StyleStudioTest.lua, `stickyhidden` and `DevPinBack`), already fixed in e5f16aec.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
