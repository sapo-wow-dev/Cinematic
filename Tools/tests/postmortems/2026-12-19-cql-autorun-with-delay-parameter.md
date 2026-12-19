# Post-mortem: CQL autorun with delay parameter
Date: 2026-12-19. Runs: 3 (budget 3), 1 wasted. Ledger: Tools/tests/cql-held-words.md

## Runs (from the queue's history)
  run 1 q62fc heldword full | why first | answers: does word[seconds] fire at 5 s in game, standing still with no event and while auto-running, and drop at once on stop | forever DONE pass=3 fail=0 skip=0
  run 2 q7b25 heldword still | why next-build | answers: does not always[secs:5] compile and fade the minimap at 5 s in game | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 3 q3f3a heldword still | why test-bug | answers: was the minimap already down, or is not always[secs:5] refused or false at once in game | forever DONE pass=1 fail=0 skip=0

## What went wrong
q7b25: the still step timed a fade without checking the minimap was up first, and logged neither the
rule's reading nor the samples, so "gone at 1.07 s" could not be explained.

## What would have caught it before the run
The offline play starts with the minimap at full, so it could not. Reading the step: it had no "up
before the rule" wait and no line saying the rule was read.

## Changes made because of it
Dev/RuleWordsTest.lua:910 (HeldUp: the minimap brought up by "always" before the timed rule) and
Dev/RuleWordsTest.lua:917 (HeldRead: read or refused, its answer, the count due), and an alpha sample
every 0.5 s in Fade.

## Cause
cause: test-bug
