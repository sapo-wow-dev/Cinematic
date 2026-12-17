# Post-mortem: Support: combat text, Damage Meter flip with CineMode
Date: 2026-12-17. Runs: 7 (budget 3), 3 wasted (runs 1-3; run 7 q494f, after the player's /cine log, loaded Quality of Life and settled the two-holder case: no flip). Ledger: Tools/tests/cine-combat-text.md

## Runs (from the queue's history)
  run 1 q8337 cinetext  | why first | answers: Does CineMode write the Damage Meter setting (damageMeterEnabled)? Does the combat text setting flip against its start value in or out of CineMode, with Text on You off and on? | forever DONE pass=9 fail=0 skip=0  WASTED (test-bug)
  run 2 q5486 cinetext  | why test-bug | answers: Does Hide combat text turn the game's combat text off in CineMode and back on after (Text on You off)? What happens with Text on You on? Does CineMode ever write damageMeterEnabled? | forever DONE pass=9 fail=1 skip=0  WASTED (setup)
  run 3 q0c9f cinetext  | why setup | answers: Does Hide combat text turn the game's combat text off in CineMode and back on after, Text on You off and on? Does CineMode ever write damageMeterEnabled? | forever DONE pass=9 fail=1 skip=0
  run 4 qae30 cinetext  | why new-question | answers: Q2: which gate keeps Hide combat text from writing enableFloatingCombatText in CineMode (Setting value, Keep yours, holder, lingering) | forever DONE pass=9 fail=1 skip=0
  run 5 q7ecf cinetext  | why new-question | answers: Q2: why ns.Setting(hideCombatText) is false with its page and tick on (part left out, other gate) | forever DONE pass=9 fail=1 skip=0
  run 6 q4893 cinetext row | why missed-state | answers: Does the game's combat text follow CineMode through Text on You's Show in row (the one path left that writes it with Quality of Life not loaded)? | forever DONE pass=1 fail=0 skip=0

## What went wrong
Runs 1-3: the test set Hide combat text without checking that Cinematic would read it. Run 1 set it with CineMode already on (nothing written), run 2 left Quality of Life's page switch off, run 3 turned the page on but the Quality of Life part itself was not loaded (loadQoL false, off for new installs), so ns.Setting still said false. Each verdict said FAIL or a vacuous PASS about CineMode when the feature never ran. Runs 4-5 added the why lines that named the gate.

## What would have caught it before the run
Reading ns.Setting (Core.lua:2238) and the key's page list (Core.lua:2022) before run 1: it names the page switch and the left-out part gate. One `ns.Setting(<key>)` check in the test's setup, as a Skip with the reason.

## Changes made because of it
Dev/CineCombatTextTest.lua step hide: Skips with the reason when ns.Setting(hideCombatText) reads false, instead of testing CineMode against a feature that is off. The why lines (Why()) stay in the test. Not done: a kit-wide preflight for "the setting under test reads false"; it would need each test to name the keys it depends on (Define `reads = {...}`), not built.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: setup
