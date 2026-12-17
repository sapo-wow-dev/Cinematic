# Post-mortem: Cinemode click-through behavior
Date: 2026-12-17. Runs: 8 (budget 3), 2 wasted. Ledger: Tools/tests/click-through.md

## Runs (from the queue's history)
  run 1 q7b19 clickthrough  | why first | answers: does every hidden group take no clicks; does a fade-up take none till it arrives, then back | forever DONE pass=3 fail=3 skip=0
  run 2 q5a59 perf clickswalk | why new-question | answers: ms and KB of one walk over all faded groups (was 18 bars: 5.8 ms, 270 KB) | forever DONE pass=0 fail=1 skip=0
  run 3 qa5e7 clickthrough  | why next-build | answers: which frame has no GetChildren; hidden frames off; fade-up none till arrival | forever DONE pass=6 fail=0 skip=0
  run 4 q22f6 perf clickswalk | why next-build | answers: ms and KB of one walk over all faded groups (was 18 bars: 5.8 ms, 270 KB) | forever DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 5 qa540 clickthrough  | why test-bug | answers: are all hidden frames incl. the quest tracker off (qa5e7 checked 3 of 58); what the earlier nil GetChildren frame was | forever DONE pass=6 fail=0 skip=0  WASTED (test-bug)
  run 6 q5e10 clickthrough hidden | why test-bug | answers: which hidden frames are never walked and why (target, shrink, ownAlpha) | forever DONE pass=1 fail=1 skip=0
  run 7 q4d24 clickthrough  | why next-build | answers: does every hidden frame (quest tracker too) lose clicks within the wait; is the nil GetChildren error gone; fade-up still takes none | forever DONE pass=5 fail=1 skip=0
  run 8 q9020 clickthrough  | why next-build | answers: does every hidden frame (action bars, cooldowns, chat too) lose clicks within the wait now | forever DONE pass=6 fail=0 skip=0

## What went wrong
- Run 1 (q7b19): the walk threw on a Texture entry (no GetChildren); the throw also left the fade list holey (18212). My offline stand-ins all had GetChildren, so nothing offline could see it.
- Runs 3 and 5 (qa5e7, qa540) passed on checks that were too loose: step 1 read after 1.5 s (3 of 58 walked), then subtracted the unwalked from its own total (18 of 58 "nearly every"). Both greens were false; run 4's perf run was also wasted, only needing the walk to finish.
- Run 6-7 found the real latency: the 6-per-frame cap deferred walks to the next pass at rest, seconds apart (46 of 58 in 15 s; then 20 of 45). Only a game run shows how often passes run at rest.

## What would have caught it before the run
- A region entry in the offline test (the game's own managed list has Textures and FontStrings; I never checked what ns.managed holds before widening the walk from bars to every group).
- A step-1 check that fails when anything is unwalked, written the first time: a "nearly every" threshold that subtracts what it didn't check can never fail.
- Reading how often the pass runs at rest (tickrest) before choosing a per-pass cap.

## Changes made because of it
- Dev/ClickThroughTest.lua step hidden: waits for every hidden frame's walk, fails unless every non-region one was walked and checked, and names any that were not (the check that exposed 40 of 58, and later 25 of 45).
- Tools/offline/clickthrough.lua: a Texture entry (skipped, no error) and 20 frames hidden at once (6 walked in the frame, the timer finishes the rest in 3 drains).
- Frames.lua ns.QueueClicksWalk / UpdateEntryClicks: regions skipped, deferred walks on their own timer.
- Tools/errors/known.lua clicks-walk-region-entry: the rule that an entry's frame can be a region.
- No queue/preflight change: a rule "a test's pass threshold must not subtract unchecked items" would need a lint on r:Verdict text, which can't read the arithmetic.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
