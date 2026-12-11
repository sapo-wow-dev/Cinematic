# Post-mortem: NPC nameplate display by service type
Date: 2026-12-11. Runs: 4 (budget 3), 2 wasted. Ledger: Tools/tests/plate-service-row.md

## Runs (from the queue's history)
  run 1 qe018 npctitle place service row | why first | answers: Does the Service NPCs plate row keep titled NPCs' whole plates up in CineMode with Friendly NPCs off, keep untitled friendly NPCs down, and let them go when turned off? | forever DONE pass=0 fail=0 skip=0  WASTED (test-bug)
  run 2 qb2d3 npctitle place 9 | why test-bug | answers: Does the Service NPCs plate row keep titled NPCs' whole plates up in CineMode with Friendly NPCs off, keep untitled friendly NPCs down, and let them go when turned off? | forever DONE pass=3 fail=0 skip=0
  run 3 q8432 npctitle place 9 | why new-question | answers: With its own Kinds, does unticking Vendors on the plate row (Names' ticked) drop vendors' plates and keep trainers', and does the row still work as before? | forever DONE pass=0 fail=0 skip=1  WASTED (all-skip)
  run 4 qc90d npctitle place 9 | why setup | answers: With its own Kinds, does unticking Vendors and Repair on the plate row (Names' ticked) drop vendors' plates and keep trainers', and does the row still work as before? | forever DONE pass=4 fail=0 skip=0

## What went wrong
- qe018: the new step's key was "service row". The queue kept it as a key, the game split the run's words at the
  space ("service", "row"), matched no step and ran step 1 alone, saying nothing.
- q8432: step 1 ("place") went on at the player's Ready (3 s) with no trainer or vendor near: an open field, one
  boar plate. Step 9 then had nothing to check and skipped.

## What would have caught it before the run
- qe018: the queue knew the step list; a key with a space can't survive the game's word split. A check at `add`.
- q8432: the place step trusted a timer and a button instead of the game's state (a plate with a title near), the
  thing every later step needs. Reading the step before reusing it.

## Changes made because of it
- Tools/testqueue.py:381 step_words sends a key with a space as its step number; selftest pins it
  (Tools/testqueue.py:799).
- Dev/NpcTitleTest.lua:361 the place step turns friendly NPC plates on and waits until a titled NPC's plate is near,
  no Ready button; a neutral mob no longer counts as an untitled friendly NPC.

## Cause
cause: test-bug
