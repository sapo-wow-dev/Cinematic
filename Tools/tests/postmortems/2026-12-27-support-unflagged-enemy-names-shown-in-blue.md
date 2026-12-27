# Post-mortem: Support: unflagged enemy names shown in blue
Date: 2026-12-27. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/enemy-flag-names.md

## Runs (from the queue's history)
  run 1 q9cee enemyname  | why first | answers: Q1 what the game's reads say about a real unflagged enemy; Q2 our name on them is yellow; Q3 the game's own name color for them | forever DONE pass=0 fail=0 skip=1  WASTED (all-skip)
  run 2 qbce8 enemyname  | why test-bug | answers: Q1 what the game's reads say about a real unflagged enemy; Q2 our name on them is yellow; Q3 the game's own name color for them; Q4 which game setting gives them a nameplate | forever DONE pass=1 fail=2 skip=0
  run 3 q39b0 enemyname  | why new-question | answers: Q2 our name yellow on an unflagged enemy with a nameplate; Q5 do unflagged enemies get a nameplate at all, or flagged ones alone; Q6 which name setting hides the game's blue name | forever DONE pass=1 fail=0 skip=0
  run 4 q7b76 enemyyellow  | why next-build | answers: Q7 a flagged enemy while you aren't flagged: they can't attack you, our name soft yellow; Q6 Enemy players on Never takes the game's blue name away | forever DONE pass=1 fail=1 skip=1
  run 5 q4f75 enemyyellow never | why next-build | answers: Q6 Enemy players on Never now takes an unflagged enemy's blue name away | forever DONE pass=2 fail=0 skip=0

## What went wrong
- Run 1 (wasted): the test waited on the very read it was meant to check, so every step skipped, and it logged too little to say why.
- Runs 2 and 3: they tested a color fix aimed at the wrong thing. The blue name is the game's own; ours was never on that player.
- Run 4: found the real bug (Never left the game's enemy names on). Its yellow half needed the user unflagged, which they weren't.

## What would have caught it before the run
- Reading ns.UpdateCVars and ns.plates.NamesOnPlates (Effects.lua) first: whether Never turns the game's setting off is plain there,
  and nevernamesmatrix.lua shows it offline. Asking "whose name is it, the game's or ours?" before planning a color.

## Changes made because of it
- Tools/engine/rules/nameplates-units.lua:1875: rule forever.plate.unflagged-enemy-none (an unflagged enemy never gets a nameplate).
- Tools/offline/nevernamesmatrix.lua: which game names each Names row turns off, 432 cells a client.
- Dev/PartyNameColorTest.lua:260: the test finds its target by the game's reads, not by the answer under test.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
