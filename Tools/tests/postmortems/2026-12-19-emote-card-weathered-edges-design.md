# Post-mortem: Emote card weathered edges design
Date: 2026-12-19. Runs: 6 (budget 3), 0 wasted. Runs 5 (qb5bd, 15 pass) and 6 (qaae1, 15 pass) were each a new look the user picked from a mock. Ledger: Tools/tests/emote-quest-window.md

## Runs (from the queue's history)
  run 1 qe7ae questframeart  | why first | answers: Q1-Q4: atlas coords, whether the game's frame layout fits a 300x118 card, stretched or nine-cut parchment, what else is on QuestFrame | forever DONE pass=5 fail=0 skip=0
  run 2 qfa30 emotefit quest | why next-build | answers: Q5: does the built Quest window card draw clean in game (corners, parchment, real face, no portrait, long name, 6 emotes, 150%, gamepad icons)? | forever DONE pass=7 fail=0 skip=0
  run 3 qed7a emotefit quest | why next-build | answers: Q6 the warmed stone and tray behind the emotes draw clean in game | forever DONE pass=7 fail=1 skip=0
  run 4 qd8d3 emotefit quest | why new-question | answers: Q6 cast bar under the tray draws clean; why two 150% six-emote cards were missing from their shots | forever DONE pass=15 fail=0 skip=0

## What went wrong
- Runs 3 and 4 came from the user's changes to the look after seeing it (tray, then cast bar): expected.
- Run 3 passed all its card checks while two of its seven shots showed the backing and no card. Only
  opening the shots showed it: nothing checked that the card was still up when it was shot.

## What would have caught it before the run
A verdict on the card's shown state and alpha right after each shot.

## Changes made because of it
- Dev/EmoteFitTest.lua, after r:Shot in Style(): a verdict per card, "still up at the shot" (shown,
  effective alpha, age, leaving, mouse over, strata, level). Run 4: seven of seven up, alpha 1.00.
  The cause of run 3's two empty shots is not known.

## Cause
cause: new-question
