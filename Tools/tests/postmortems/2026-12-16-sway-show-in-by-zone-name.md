# Post-mortem: Sway show-in by zone name
Date: 2026-12-16. Runs: 6 (budget 3), 3 wasted. Ledger: Tools/tests/head-sway.md

## Runs (from the queue's history)
  run 1 q553e headsway backsetup partial | why first | answers: Q1: does a tiny nonzero Strength (0.01) live drop sway, and does 4 written back live bring it back (is the one-way only about 0)? Q2: does Standing Strength 0 live drop the dance sway and its loaded value written back bring it back? Decides if a zone-name rule can switch Head Sway off AND on with no reload. | forever STOPPED pass=0 fail=0 skip=0  WASTED (stopped)
  run 2 qa945 headsway backsetup partial | why user-redo | answers: Q1: does a tiny nonzero Strength (0.01) live drop sway, and does 4 written back live bring it back (is the one-way only about 0)? Q2: does Standing Strength 0 live drop the dance sway and its loaded value written back bring it back? Decides if a zone-name rule can switch Head Sway off AND on with no reload. | forever STOPPED pass=0 fail=0 skip=0  WASTED (stopped)
  run 3 q2998 headsway backsetup partial | why user-redo | answers: Q1: does a tiny nonzero Strength (0.01) live drop sway, and does 4 written back live bring it back (is the one-way only about 0)? Q2: does Standing Strength 0 live drop the dance sway and its loaded value written back bring it back? Decides if a zone-name rule can switch Head Sway off AND on with no reload. | forever DONE pass=1 fail=0 skip=0
  run 4 q4322 headsway backsetup hearth | why new-question | answers: Q1: after a loading screen (hearth or portal), are the head settings still as written (0.01 live) or reset? Q2: is the dance then off as left, and does 4 written back turn it on? Decides if a zone rule survives entering a house or a new zone. | forever DONE pass=1 fail=0 skip=0
  run 5 q3a98 headsway backsetup hearth partial | why new-question | answers: Q1: on retail, does Strength 0.01 written live turn Head Sway off and the loaded value written back turn it on again (as q2998 on Forever)? Q2: on retail, does a loading screen (hearth or portal) keep the live write (as q4322 on Forever)? hearth runs before partial: partial ends with 0 live, which can't be undone. | retail DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 6 q0496 headsway backsetup hearth | why test-bug | answers: Q1: on retail, after 0.01 written live and a loading screen (hearth or portal), is sway still off as left, and does 4 written back turn it on? q3a98's hearth was void: its partial step ran first and wrote 0 live (one-way). | retail DONE pass=1 fail=0 skip=0

## What went wrong
- runs 1-2 (q553e, qa945): stopped at the second "Say it again" prompt about 6 s after it was asked; the log never says what stopped them. Cause not known.
- run 5 (q3a98): queued "backsetup hearth partial" assuming queue order; the kit runs steps in the test file's order, so partial (ends with Strength 0 live, one-way) ran first and voided the hearth read. Redone as run 6.

## What would have caught it before the run
- Run 5: the queue comparing the words' order with the file's step order. Nothing checked that.
- Runs 1-2: not known.

## Changes made because of it
- Tools/testqueue.py order_problem (called in add, before blocked_problem): refuses steps named out of the test file's order and prints the order to queue. Selftest check added next to the step_words checks; selftest passes.
- Not changed: the runs 1-2 stop (no cause in the log to fix).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
