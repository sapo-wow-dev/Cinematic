# Post-mortem: Feature: Fishing quick recast + auto lures
Date: 2026-12-31. Runs: 3 (budget 3), 1 wasted. Ledger: Tools/tests/fishing-recast-lures.md

## Runs (from the queue's history)
  run 1 qf868 fishcast  | why first | answers: Q1 recast over a cast, Q2 global cooldown, Q3 early reel starts our pause, Q4 one-click lure, Q5 skill and enchant readable, Q6 got-away message | forever DONE pass=3 fail=0 skip=1
  run 2 q1979 fishcast  | why next-build | answers: Q3 early reel starts no pause, Q4 one-click lure on the pole, Q5 skill bonus with a lure on | forever DONE pass=5 fail=0 skip=1  WASTED (setup)
  run 3 qc4fa fishcast lure | why setup | answers: Q4 one-click lure on the pole, Q5 skill bonus with a lure on, Q8 why right-click was slow to start casting | forever DONE pass=2 fail=0 skip=1

## What went wrong
Run 1's reel step passed on any end of the cast, so a second click on its button counted as a reel. Its lure step, and run
2's, skipped: no lure in the bags. Run 3's lure step asked for a cast the user had already made while it waited, and hung.

## What would have caught it before the run
The lure: asking the user before queueing whether they had one, rather than only naming it in --needs. The false pass and
the hang: reading each step for "what if the user clicks early, or clicks the other thing".

## Changes made because of it
Dev/FishCastTest.lua:177 (a reel counts only with no new cast), :199 (a cast already made counts, never asked for again),
:78 (says every 5 sec why right-click isn't casting). Engine rules forever.fishing.recast-over-cast and
forever.fishing.lure-one-click. No queue change for the missing lure: --needs is free text, so the queue can't check bags.

## Cause
cause: setup
