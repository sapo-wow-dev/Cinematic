# Post-mortem: Support: controller freeze on party invite
Date: 2026-12-19. Runs: 3 (budget 3), 1 wasted. Ledger: Tools/tests/party-invite-pad.md

## Runs (from the queue's history)
  run 1 qb24c padparty  | why first | answers: Q1 which controller value turns an addon's and after which call; Q2 at login or only after play; Q3 does Controller Forever's taint record name it | forever DONE pass=3 fail=0 skip=0  WASTED (test-bug)
  run 2 q5ee9 padparty  | why test-bug | answers: Q1 which controller value turns an addon's and after which call; Q2 after play; Q3 does Controller Forever's taint record name it | forever DONE pass=4 fail=0 skip=0
  run 3 q3700 padparty  | why missed-state | answers: Q1 which controller value turns an addon's and after which call; Q2 after walk camera play; Q3 does Controller Forever's taint record name it | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Run 1: Done was clicked 2 sec after the ask, so no action was tested, yet the step passed.
- Run 3 (avoidable): run 2 never started the walk camera, though the player's log showed it just before the first block.

- Runs 4, 5: Done anyway right away, nothing done; the steps need a second player, which Run all can't promise.

- Run 6 reproduced it: the lead was the user's (our rows in the game's own menu). A grep for every hook into a game menu belonged before run 1.

## What would have caught it before the run
- A step that waits for each action it needs, not a Done button.
- Listing, from the player's log, every state just before the first block and requiring each in run 1.

## Changes made because of it
- Dev/PadPartyTest.lua:143 (ACTIONS + Watcher): each action is watched for, the walk camera first; "Done anyway" records what was missed.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
