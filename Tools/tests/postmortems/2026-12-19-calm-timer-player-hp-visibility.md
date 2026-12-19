# Post-mortem: Calm timer player HP visibility
Date: 2026-12-19. Runs: 13 (budget 3), 4 wasted. Ledger: Tools/tests/calm-hp-flash.md

## Runs (from the queue's history)
  run 1 q9c32 calmhp  | why first | answers: does the player frame go hidden and come back after the Calm Timer's end (the user's report); which fade/curve/event state each frame shows when it does | forever DONE pass=0 fail=0 skip=1  WASTED (all-skip)
  run 2 qf263 calmhp  | why test-bug | answers: does the player frame go hidden and come back after the Calm Timer's end (the user's report); which fade/curve/event state each frame shows when it does; which cause held the pre-wait open in q9c32 | forever DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 3 q532e calmhp  | why test-bug | answers: does the frame go plain-0 hidden after the Calm Timer and come back (user's report) at full health; which code writes the alpha when it does | forever DONE pass=2 fail=1 skip=0
  run 4 q7130 calmhp  | why missed-state | answers: Q6: with LOW health at the Calm Timer's end, does a plain part-way write dim the player frame (the player's report: killing mobs at low hp); shots around the end | forever DONE pass=2 fail=1 skip=0
  run 5 qbba8 calmhp regen | why new-question | answers: Q7: with the player's settings, does the player frame move down and back up within 2 s while health comes back out of a fight | forever DONE pass=2 fail=1 skip=0
  run 6 qb92d calmhp regen | why new-question | answers: Q8: run 6 qbba8 saw the frame's ease move 7 times, 6 pairs ~0.5 s apart; does it show in screenshots (frame comes back for half a second)? | forever DONE pass=2 fail=1 skip=0
  run 7 qa617 calmhp drink | why missed-state | answers: Q11 does the frame hide and come back while drinking; Q12 what the Frame log and ease do during a drink | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 8 q6947 calmhp drink | why test-bug | answers: Q11 does the frame hide and come back while drinking from under half mana; Q12 what the Frame log and ease do as mana crosses 85% | forever DONE pass=1 fail=0 skip=0
  run 9 q3fd5 calmhp drink | why missed-state | answers: Q13 long drink: frame hides and comes back; Q14 a plain low alpha write left standing | forever DONE pass=1 fail=0 skip=0  WASTED (setup)
  run 10 qcd4b calmhp drink | why setup | answers: Q13 long drink from under half mana: does your frame hide and come back | forever DONE pass=1 fail=0 skip=0
  run 11 q90e6 calmhp watch | why next-build | answers: Does the Frame log show Fight ended and Calm Timer started and ended, and do the lines fit the panel | forever DONE pass=9 fail=0 skip=0
  run 12 q8b35 calmhp sip | why new-question | answers: Are a drink's and food's buffs found by the names of spells 430 and 433 on Forever, so the Frame log shows Started and Stopped drinking and eating | forever DONE pass=4 fail=0 skip=0
  run 13 q1899 calmhp longlines | why next-build | answers: Do wrapped event rows lay out right, none cut off | forever DONE pass=1 fail=0 skip=0

## What went wrong
- Run 1: the pre-wait for a running Calm Timer sat 3 minutes and the step skipped.
- Run 2: passed, but could not answer it for an unhurt player, so run 3 was needed.
- Runs 3 to 6: the test FAILed on things nobody could see (plain writes the curve wrote over, ease moves).
- Run 7: the click came 4 s before the Calm Timer ended and mana was already over the 85% share soon after.
- Run 9: a level 43 druid, mana 92% at the first shot, then cat form, so the blue bar showed energy.
- Runs 1 to 6 all started from a fight. The player sees it while drinking, which no run had tried until run 7.
- Run 11: the six calm-end shots were timed for the first end; a restart pushed the real end past them.
- Runs 11 to 13 built the Frame log's event lines: new work, not repeats. 13 came from a cut-off line in run 12.

## What would have caught it before the run
- Asking the player early what they were doing and what health and mana showed (drinking came out late).
- A test that waits for every running timer to end and reads the right power type before it asks for the state.
- Reading the drawn text's width in the same run that first showed the panel.

## Changes made because of it
- The drink step waits for the Calm Timer to end before asking: Dev/CalmHpTest.lua:464.
- Its blue bar reads mana (power type 0) in any form, and the prompt says no forms: Dev/CalmHpTest.lua:423, :466.
- A dim frame is counted only for a plain part-way write left as the last one: Dev/CalmHpTest.lua:211.
- New hands-off step that makes the longest Frame log lines and reads IsTruncated: Dev/CalmHpTest.lua:587.
- Not made: nothing in the kit re-times shots when a Calm Timer restarts (only this test takes shots around its end).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
