# Post-mortem: CineMode keeps plates on
Date: 2026-12-12. Runs: 3 (budget 3), 1 wasted. Ledger: Tools/tests/plate-options-login.md

## Runs (from the queue's history)
  run 1 q63c9 cvartrace 6 7 | why next-build | answers: Q15 the key put back, Q16 no blink, Q17 the two settings written in a fight, Q18 your own values after CineMode, Q20 the options page at your values, Q21 set there, ours back as it closes | forever DONE pass=6 fail=1 skip=0
  run 2 q7ac0 cvartrace 6 | why next-build | answers: Q15 the key put back, Q16 no blink, Q17 the two settings written in a fight, Q18 your own values after CineMode, Q22 why the real key changed nothing in q63c9 | forever DONE pass=0 fail=2 skip=0  WASTED (test-bug)
  run 3 qdc2e cvartrace 6 | why test-bug | answers: Q15 the key put back, Q16 no blink, Q17 the two settings written in a fight, Q18 your own values after CineMode, Q22 why the real key changed nothing in q63c9 | forever DONE pass=23 fail=1 skip=0

## What went wrong
Run 1: the step rested on one real key press; it changed nothing (cause still open, Q22) and the step ended, leaving Q15-Q18 unanswered.
Run 2: the test pressed the key with RunBinding, which the game refuses to addons. The offline stand-in let it through.

## What would have caught it before the run
Run 1: the same checks not hanging on the player's press. Run 2: asking whether an addon may call RunBinding before using it; no rule or past use of ours said so, and the key's own lines (Bindings_Camelot.xml) needed no such call.

## Changes made because of it
Dev/CVarTraceTest.lua PlateKey: the real key is one check; the rest goes on without it, on the key's own lines.
Tools/offline/platekeykit.lua:114: RunBinding errors there, as in game.
Tools/engine/rules/ui-frames.lua:2364 forever.keys.runbinding-forbidden; Tools/errors/known.lua:1434, whose pattern fails errors.py check on any new RunBinding call.

## Cause

cause: test-bug
