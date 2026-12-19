# Post-mortem: Support: minimap not revealing ore nodes
Date: 2026-12-19. Runs: 6 (budget 3), 4 wasted. Ledger: Tools/tests/dot-sweep-parked.md

## Runs (from the queue's history)
  run 1 q2309 dotsweep  | why first | answers: Q1 sweep from parked brings the minimap up; Q2 parked and unparked right; Q3 quest outline during a sweep; Q4 areas still drawn after | forever DONE pass=3 fail=2 skip=0  WASTED (test-bug)
  run 2 qb38e dotsweep areas | why test-bug | answers: Q3 quest outline during a sweep; Q4 areas still drawn after sweeps | forever DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 3 q5565 dotsweep areas | why test-bug | answers: Q3 quest outline during a sweep | forever DONE pass=2 fail=0 skip=0
  run 4 q52cf dotsweep areas | why new-question | answers: does turning Track Quest POIs off during a sweep hide the arc, and are the entry and areas back after | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 5 qbb96 dotsweep areas | why test-bug | answers: does turning Track Quest POIs off during a sweep hide the arc, and are the entry and areas back after | forever DONE pass=2 fail=2 skip=0  WASTED (setup)
  run 6 q7ba0 dotsweep areas | why setup | answers: does turning Track Quest POIs off during a sweep hide the arc, and are the entry and areas back after | forever DONE pass=4 fail=0 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- Run 1: step 2 left the quest reveals on, so an area held the map up and no search ran.
- Run 2: the kit's 1.5 s wait put every shot after the ~1 s search, and the step passed anyway.
- Run 4: a Mithril Deposit 98 yd off held the map up; the step needed a dot-free spot.
- Run 5: Track Humanoids had replaced Find Minerals; the step asked in words and never checked. Extra clicks on Ready did nothing visible.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- Reading what holds the faded minimap up (reveals, a found dot) and setting each off in the step.
- A check of the step's own setup (gathering tracking on) in place of words in the box.
- Judging a shot by whether the thing was still happening when it was taken (added in run 3).

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Dev/DotSweepParkTest.lua:113 waits for ore or herb tracking, box closing by itself.
- Dev/DotSweepParkTest.lua:120 passes over found dots for the step (UI/NodeSweep.lua ns.devSkipDotsTill).
- Dev/DotSweepParkTest.lua:157 shoots at set moments and counts a shot only if the search had the map; control shots at :171 prove the shots can show the arc.
- Dev/TestKit.lua:1296 (all tests): a click that answers a wait shows HANDS OFF and "Got it", button gone; pinned in Tools/offline/testkit.lua.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
