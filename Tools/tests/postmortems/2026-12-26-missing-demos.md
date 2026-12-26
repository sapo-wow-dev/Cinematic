# Post-mortem: Missing demos
Date: 2026-12-26. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/overview-page.md

## Runs (from the queue's history)
  run 1 qa213 overview visiondemos | why first | answers: Q18: do the three demos play over the real screen, whole, readable and with the quest's models drawn, with CineMode on, and is everything as it was after? | forever DONE pass=13 fail=0 skip=0; retail DONE pass=13 fail=0 skip=0
  run 2 q387d overview visionrows | why next-build | answers: Q19: do the nine other Vision demos play from their rows with the window out, on screen and clear of the notice, easy to see, everything gone after Stop? | forever DONE pass=35 fail=1 skip=0; retail DONE pass=36 fail=0 skip=0
  run 3 q5bb0 overview visionspots | why next-build | answers: Q19: are Heal and Damage clear of your character, and Emote's notice on one line? | forever DONE pass=15 fail=0 skip=0; retail DONE pass=15 fail=0 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
Run 2's one fail was the test's: it wanted Death Vision's banner on a character with Card Vision off, where a real death shows none either.
Run 3 was avoidable: Heal's frames and Damage's bar in the middle of the screen sat on top of the player's character.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
Run 2's fail: reading which switches a card needs (ns.CardOn) before writing the check.
Run 3: run 1's own shots, which show where the character stands (the middle, from about 45% down), looked at before picking the place.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
Dev/OverviewPageTest.lua:99: the banner is checked against ns.CardOn("death"), not always expected.
Dev/OverviewPageTest.lua:78: VisionRows(r, only) plays just the rows named, so a re-check takes 30 s, not 75 (step visionspots).
Tools/offline/visiondemos.lua: pins Heal left of the character and Damage over it.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
