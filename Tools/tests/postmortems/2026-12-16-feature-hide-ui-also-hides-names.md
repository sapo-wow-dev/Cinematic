# Post-mortem: Feature: Hide UI also hides names
Date: 2026-12-16. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/hide-ui-names.md

## Runs (from the queue's history)
  run 1 q6ee0 petname hidden | why first | answers: Q1 who draws the left-up name, Q2 SetInWorldUIVisibility(false), Q3 pet plates off, Q4 pet name settings with CineMode off (Tools/tests/hide-ui-names.md); players' plates are read too | forever DONE pass=2 fail=0 skip=0
  run 2 qeafd petname hidden | why missed-state | answers: Q1 the CineMode on case with the pet targeted, Q2 in-world off with CineMode off, Q4 players and NPCs names held off | forever DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 3 q837c petname hidden | why test-bug | answers: Q1 CineMode on with a pet targeted, Q4 players and NPCs names held off with the UI hidden | forever DONE pass=2 fail=0 skip=0
  run 4 qd4c2 petname hidden | why confirm | answers: the built fix: names held at 0 while the key hides the UI (CineMode off), back as the UI is | forever DONE pass=6 fail=0 skip=0

## What went wrong
- Run 2 (wasted): I added "in-world UI off, read, then in-world UI on" in the middle of the CineMode-off steps. The `true` call put the plates back over the hidden UI, so every shot after it (5c, 6, 7) was drawn with plates the key had hidden: nothing after 5b could be read. The same run asked "target a pet" with only a Ready button, so a player was targeted (shot 1) and the CineMode-on pet case was never exercised.
- Run 1 was the first read of a probe taken off the queue earlier; its pet was untargeted, which left the CineMode-on case open (the part that needed run 3 too).
- Run 4 is the confirm run after the build: past the 3-run budget by design (probe, probe, probe, build check), only run 2 wasted.

## What would have caught it before the run
- Run 2's taint: reading the earlier shots of run 1 first (plates 0 with the UI hidden) shows plates are the thing a restore call brings back; any step that undoes a probe's call belongs LAST in the step, not in the middle.
- The untargeted pet: the step's own wait (`WaitFor` with only a Ready button) had no check function for "target a pet", unlike the `near` step in the same file, which did.

## Changes made because of it
- Dev/PetPlateTest.lua:544 (and :495 already): the hidden step's wait now has a `check` that a pet is targeted (it waits until one is), instead of a Ready button the player can press with a player targeted.
- Dev/PetPlateTest.lua:558: the in-world probe stays only in the CineMode-on steps (3), where a restore taints nothing after it; the CineMode-off step 5b and its `true` call are gone, so no undo call sits mid-run. Tools/offline/petnamehidden.lua:82 pins the shot count and the one-call count (inWorld == 1) so it can't come back unnoticed.
- (The skill's "a probe that undoes its own call mid-run" rule is not a code change; not added to the skill.)

## Cause
cause: test-bug
