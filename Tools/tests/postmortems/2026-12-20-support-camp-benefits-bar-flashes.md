# Post-mortem: Support: Camp Benefits bar flashes
Date: 2026-12-20. Runs: 4 (budget 3), 2 wasted. Ledger: Tools/tests/campbar.md

## Runs (from the queue's history)
  run 1 qceb9 campbar  | why first | answers: Q1 does the buff keep renewing while seated, Q2 how often the bar fades in and why | forever DONE pass=2 fail=0 skip=1  WASTED (setup)
  run 2 q1c40 campbar  | why setup | answers: Q1 does the buff keep renewing while seated, Q2 how often the bar fades in and why, Q4 is it only given with no rested XP | forever DONE pass=0 fail=1 skip=2
  run 3 qa4a7 campdebuff  | why new-question | answers: Q4 does rested XP or its debuff block Camp Benefits, and which debuff shows | forever DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 4 q0e34 campbar  | why test-bug | answers: Q1 renewals while seated, Q4 a sit with Boosted Rest and rested XP, the bar once a sit and back on the next | forever DONE pass=6 fail=0 skip=1

## What went wrong
- Run 1: a 3 minute watch for a buff without checking what the character could be given.
- Run 2: stopped at setup on rested XP, a rule taken from one report and never tested.
- Run 3: campdebuff logged no end times after the buff came, showed no bar, watched 90 s,
  so a setup the user had to build (the debuff on) would have answered little.
- Run 4: full, but the buff it needed to renew never came.
- Run 5: proved the fix, then its step 4 waited on a card that shows once a minute, with
  nothing on screen to say why; the user reported the test broken and skipped.

## What would have caught it before the run
An audit of the test against its open questions before queueing: every state the
character can be in logged and none stopping the run, the fix itself on screen, a watch
long enough for two grants. Asked for by the user ("expensive to set up") before run 4.

## Changes made because of it
- Dev/CampBarTest.lua: one test, no early stop on rested XP or what's on you; logs both
  auras' ends; watches the bar; a stand mid-watch asks you back down and goes on; a run
  with fewer than two grants is SKIP, not PASS.
- Tools/engine/rules/secrets-combat.lua, forever.campfire.camp-benefits-rested: what a
  sit gives, and that Camp Benefits does not always come.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug

After run 5: Dev/CampBarTest.lua's second sit cut; a step waits on nothing with its own
rate limit.
