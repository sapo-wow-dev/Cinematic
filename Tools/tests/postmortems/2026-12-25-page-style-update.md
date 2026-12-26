# Post-mortem: Page style update
Date: 2026-12-25. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/duel-vision-page.md, Tools/tests/roll-look.md

## Runs (from the queue's history)
  run 1 qdbfe vispreview duel | why first | answers: Q3 the painting, class colors, icons and switches as drawn; Q4 the swipe still, then running; Q5 the play ends by itself | forever DONE pass=8 fail=0 skip=0; retail DONE pass=8 fail=0 skip=0
  run 2 q339e rolllook page timer | why next-build | answers: Q17 does the new one-page Roll Vision stand clear in game with real letters and art; Q18 its roll plays and its frame cost; Q19 Move works from the page | forever DONE pass=33 fail=0 skip=0; retail DONE pass=33 fail=0 skip=0
  run 3 qe365 vispreview duel | why next-build | answers: Q6 the ruins as drawn on Forever; Q7 every spell has its name on both | forever DONE pass=8 fail=1 skip=0; retail DONE pass=9 fail=0 skip=0

## What went wrong
Run 3 was half avoidable: run 1's retail shot showed a spell with no name, which no check had looked for. (Run 2 is Roll Vision's, not this work.)

## What would have caught it before the run
A check in run 1 that every made-up spell has a name on that client.

## Changes made because of it
Dev/HealAurasTest.lua:1055: `vispreview duel` fails when a spell in the picture has no name. It found two more on Forever in run 3.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: game-fact
