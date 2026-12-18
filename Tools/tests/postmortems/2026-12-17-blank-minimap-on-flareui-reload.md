# Post-mortem: Blank minimap on FlareUI reload
Date: 2026-12-17. Runs: 9 (budget 3), 3 wasted. Ledger: Tools/tests/minimap-reload-flash.md

## Runs (from the queue's history)
  run 1 qcb6c minimapflash  | why first | answers: What sets Minimap/MinimapCluster alpha, shown and mask at login with FlareUI, and when the frame is visible with no map | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 2 qb87a minimapflash  | why test-bug | answers: Which of our files (or FlareUI's) sets MinimapCluster alpha 0 at 2.16 s and 1 then 0 at 3.39/4.76 s | forever DONE pass=1 fail=0 skip=0
  run 3 q5b34 minimapflash  | why new-question | answers: Is the 3.5 s flash gone with the hook, and is an alpha write undone in the same call | forever DONE pass=3 fail=0 skip=0
  run 4 q1a27 minimapflash dump | why new-question | answers: Why our first fade lands 2.3 s after the map is up at login: entry made late, CineMode not on yet, or the pass/batch holding it | forever DONE pass=1 fail=0 skip=0
  run 5 qf123 minimapflash dump | why new-question | answers: What ShouldBeCinematic says during the first 3 s after a reload (busy, waiting, a delay) and whether the frames rest | forever DONE pass=1 fail=0 skip=0
  run 6 q7be1 minimapflash dump | why confirm | answers: Does the wake bring the map's first fade to under 0.6 s after the world is entered (was 2.1 s) | forever DONE pass=1 fail=1 skip=0  WASTED (test-bug)
  run 7 qb229 minimapflash dump | why test-bug | answers: Is the update tick asleep or awake but returning early during the first 2 s after a reload | forever DONE pass=1 fail=1 skip=0  WASTED (test-bug)
  run 8 qbc49 minimapflash  | why test-bug | answers: How many ms the map is drawn empty after the reload's loading screen drops, and whether the ~2 s gap is the loading screen | forever DONE pass=3 fail=1 skip=0
  run 9 q44c0 minimapflash  | why confirm | answers: After the fix, is the map drawn at most 0.12 s after the loading screen drops (was 1.89 s) | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Run 1: the caller column showed only [C] (debugstack skipped the wrong frames): one run to learn who set the alpha.
- Runs 4-7: polled on a timer. Timers and polls stop through a reload's first frame and its 1.9 s stall, so they showed a 2 s gap I took for our own lateness. I then tested two guesses (a sleeping tick, a login wake) before measuring: run 6 and 7 wasted.
- Nothing recorded the loading screen events or frame lengths until run 8, which found the cause in one run.

## What would have caught it before the run
- A per-frame record (frame length + loading screen events) in run 1 instead of a timed poll. A timer-based probe cannot see a stalled frame.
- Reading Core.lua's tick for its first-frame behavior (accumulated < TICK returns early) before guessing a sleep: a read, no run.

## Changes made because of it
- Engine rule forever.reload.first-frame-then-stall (Tools/engine/rules/ui-frames.lua, after forever.minimap.mask-restore-atlas): the first frame after a reload is drawn, then a ~1.9 s frame; record per frame, never by timer; the first frame's OnUpdate is where a fade is seen.
- Dev/MinimapReloadFlashTest.lua is the per-frame recorder (frame lengths, loading screen events, effective alpha, with a drawn-time verdict); reuse it for any "flash at a reload" report instead of a new probe.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
