# Post-mortem: Emote vision redesign
Date: 2026-12-25. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/emotepage.md

## Runs (from the queue's history)
  run 1 qafc4 emotepage  | why first | answers: Do real letters, faces and the looks' art fit; does every game emote get an uncut chip; does a dragged button land right; does the eye play; what does the page cost | forever DONE pass=31 fail=4 skip=0; retail DONE pass=31 fail=4 skip=0
  run 2 qd627 emotepage views cost | why next-build | answers: Were the 14 cards shown at once the 66 ms, and is it gone; do the two rounded boxes look right; is the layout check clean | forever DONE pass=14 fail=1 skip=0; retail DONE pass=14 fail=1 skip=0
  run 3 qd89c emotepage views cost | why next-build | answers: Is the /reload after the Campfire view clean, no crash (both Errors folders); is a moment opened from home under 25 ms (was 114); do the two boxes still look right | forever DONE pass=15 fail=0 skip=0; retail DONE pass=15 fail=0 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- Run 1: two fails were the layout check's own (it ignored scale); its cost step timed a moment opened over itself, so the 114 ms from home stayed hidden until run 2.
- Run 2: its /reload crashed WoW on both clients (an EditBox's regions moved to another frame), and the queue said DONE.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- A cost step that goes between views as a player does; a layout check in one scale.
- The crash: nothing offline knew the rule. In game, a look in the Errors folders after the run.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Dev/TestSteps.lua:427: Steps.Collisions brings every rect to the root's scale.
- Dev/EmotePageTest.lua:242: the cost step goes between views.
- Tools/style-lab/frames.lua:451: an EditBox's region given another parent is an error offline; engine rule all.editbox.regions-stay; known error crash-editbox-regions-moved.
- Tools/testqueue.py: `wait` names a new game crash report (built by another session, efe7fea9).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: game-fact
