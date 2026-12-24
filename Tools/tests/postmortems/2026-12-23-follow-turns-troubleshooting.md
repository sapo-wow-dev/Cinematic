# Post-mortem: Follow Turns troubleshooting
Date: 2026-12-23. Runs: 5 (budget 3), 2 wasted. Ledger: Tools/tests/followturns.md

## Runs (from the queue's history)
  run 1 q6a70 followturns  | why first | answers: Why the glide does nothing: which gate is shut, or does the view hold and glide | forever DONE pass=1 fail=7 skip=0  WASTED (test-bug)
  run 2 q707d followturns  | why test-bug | answers: Why the glide does nothing: does the script follower arm, hold and glide after one turn on a settled camera | forever CANCELLED by you  WASTED (user-redo)
  run 3 qf2a5 followturns  | why user-redo | answers: Why the glide does nothing: does the script follower arm, hold and glide after one turn on a settled camera | forever DONE pass=9 fail=2 skip=0
  run 4 qfc91 followturns  | why next-build | answers: Q4 holds and glides standing in the real game; Q5 orbit wakes on the key; Q6 chip | forever DONE pass=5 fail=0 skip=0
  run 5 qf2e9 followturns  | why next-build | answers: Q4 still holds and glides back standing, with the new tail and drift count | forever DONE pass=5 fail=0 skip=0

## What went wrong
- Run 1: the test read the orbit's turn state, but Auto-run and RP Walk play as scripts, so it always read 0; its "camera not off here" gate misread the same way, and it tapped the turn key 1 s after auto-run began (not armed yet). 7 false FAILs.
- Run 2: cancelled before it ran (not the test's fault); the user requeued.
- Run 3 showed both cameras already worked. The real cause of "nothing happens" was that the feature only ran under those two cameras; the user wanted it anywhere. That was knowable from the first screenshot (the user was on foot) by asking where the turn happened.
- Runs 4 and 5 were the planned build and confirm runs, not waste.

## What would have caught it before the run
- Reading which engine the cameras use (`ns.CameraOffWhy` says "plays run") and replaying a key turn in `Tools/camera-sim`, which runs the real Camera.lua: the sim shows the script follower holding and gliding in seconds, so run 1's 7 FAILs and run 3's confirmation would not have needed the game.
- Asking the user where they were turning (on foot, no auto-run) before building a test for the two cameras.

## Changes made because of it
- `.claude/skills/test/SKILL.md` (the "Widen the net" list, new bullet "Which engine a camera runs on"): a camera test names the engine path first and replays it in Tools/camera-sim before any game run.
- `Tools/camera-sim/sim.lua` (`FollowTurn` and `FollowSeq`, 81 follow scenarios): follow behavior for Auto-run, RP Walk and the standalone is now checked offline, including 51 messy 180s that found three real bugs (drift, a cut-short glide stranding the view, a slow tail).
- `Dev/FollowTurnsTest.lua`: reads the script follower (`ns.GetFollowerDebug`) for the cameras and has a settled wait before the turn tap; the two camera steps are marked proven.

## Cause
cause: test-bug
