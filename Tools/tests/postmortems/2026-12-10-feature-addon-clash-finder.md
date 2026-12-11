# Post-mortem: Feature: addon clash finder
Date: 2026-12-10. Runs: 5 (budget 3), 0 wasted. Ledger: Tools/tests/addon-clash.md

## Runs (from the queue's history)
  run 1 q3b44 addonclash  | why first | answers: Q1 found+named in game; Q2 game-frame SetAlpha hook clean; Q3 Theirs no flips + one chat line; Q4 Ours no flash; Q5 forgotten fades again | forever DONE pass=10 fail=2 skip=0
  run 2 q203b addonclash 1 | why next-build | answers: Q3 Theirs: CineMode lets go within 1 s, no flips after | forever DONE pass=8 fail=0 skip=0
  run 3 qb246 addonclash 4 | why new-question | answers: Q6 put-backs/s and by frame, counting us each, frames flagged+hooked, stack ms, idle hook calls | forever DONE pass=1 fail=0 skip=0
  run 4 q7d46 addonclash 5 | why new-question | answers: Q7 in a fight: put-backs/s and by frame, frames flagged+hooked (cast bars?), stack ms, idle hook calls | forever DONE pass=1 fail=0 skip=0
  run 5 qf475 addonclash 6 7 8 9 | why new-question | answers: Q8 the caller of the party frames' SetAlpha in a fight, with ControllerForever and alone | forever DONE pass=2 fail=0 skip=0

## What went wrong
- Run 2 (q203b) was avoidable: run 1's Theirs step failed because handing the frame over (a frame yield) only takes
  effect at the frames pass's SyncSwitches, and nothing woke that pass, so it waited for its timer (up to 5 s) while
  the frame kept flashing. The offline check called ns.SyncSwitches by hand right after the find, so it passed.
- Runs 3-5 were the user's own new questions (the finder's cost in town and in a fight, then who sets the party
  frames' alpha): not over-runs of the feature, each asked in chat and queued with --user-asked.

## What would have caught it before the run
- Reading how SyncSwitches is reached (Frames.lua's frames pass, its timer framesPass.SAFE = 5 s in Core.lua) before
  writing the offline check, and checking for the wake the way other yield-stamp users do it (the frame keys:
  ns.framesWake + ns.WakeTick, Frames.lua ~3637). An offline check that drives a path by hand hides whether the game
  ever reaches it.

## Changes made because of it
- Conflicts.lua ApplyClash: ns.framesWake = "addon clash" + ns.WakeTick (the fix itself).
- Tools/offline/addonclash.lua:113: checks the wake ("Theirs: the frames pass woken at once") instead of trusting the
  hand-called ns.SyncSwitches after it, so the same miss fails offline.
- Tools/engine/rules/ui-frames.lua: forever.party.notpresent-setalpha-in-fights and
  forever.playerframe.setalpha-hook-names-caller, so runs 3-5's findings are known before the next plan.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug (run 2: the offline check drove SyncSwitches by hand); runs 3-5 new-question (the user asked)
