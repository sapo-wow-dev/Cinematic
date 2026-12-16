# Post-mortem: Shoulder cam hub combo point offset
Date: 2026-12-16. Runs: 6 (budget 3), 2 wasted. Ledger: Tools/tests/self-text-mirror.md

## Runs (from the queue's history)
  run 1 q4400 selftextstyle combopair comboreal | why first | answers: Q1: with Style off (Follow HUD row, defaults) do two same-frame combo texts land apart or stacked? Q2: which board draws them (screen or mirror), and are their start/bottom values equal? Q3: do the game's real two combo texts behave like two made by hand? | forever STOPPED pass=1 fail=1 skip=0  WASTED (stopped)
  run 2 qfb48 selftextstyle comboreal | why test-bug | answers: Q1: do the game's real two combo texts land apart or stacked with Style off? Q2: board, start and place values for each. (combopair by hand passed in q4400: 26 apart.) | forever DONE pass=1 fail=0 skip=0
  run 3 q7d39 selftextstyle comboreal | why missed-state | answers: Q1: when the game's two combo texts are born together, are they drawn apart or on each other (mirror board)? Q2: their start and place values. | forever DONE pass=1 fail=0 skip=0
  run 4 q0105 selftextstyle comboreal | why next-build | answers: Q1: do two combo texts born together no longer touch (up >= 30, shot)? Q2: is the twin's height the real line height on Forever? | forever DONE pass=1 fail=0 skip=0
  run 5 q1e80 selftextstyle comboreal | why new-question | answers: Do two real combo texts at once now sit on different sides with Style off, and is the gap still 12+ up? | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 6 qfb9a selftextstyle comboreal | why test-bug | answers: Does the fixed verdict pass on a real together pair, 2nd beside the 1st? | forever DONE pass=1 fail=0 skip=0

## What went wrong
- run 1 (q4400): my check did arithmetic on a secret place from the mirror board (a type()=="number" test lets a secret number through), the Lua error stopped the run.
- run 2 (qfb48): the wait only needed "two combo texts up" and took a pair 1.3 s apart; it passed and proved nothing about "at once".
- run 3 (q7d39) and run 4 (q0105): not wasted, but their numbers were thought lost: the per-run log copy was missing from the saved file; the same lines were in the test's own log (selfTextStylePrevLog / selfTextStyleLog), found only after a wrong "can't read it" answer.
- run 5 (q1e80): the code was right (2nd and 3rd born 0.017 s apart split to sides 0 and -1), but the verdict compared the 1st and 2nd up, 1.4 s apart, and failed.
- The verdict also passed twice (q7d39, q0105) with the two in one column: it only asked "up >= 12", not "beside".

## What would have caught it before the run
- Run 1: a lint rule for geometry reads without a secret guard (now stepslint secret-geometry).
- Run 2: a lint rule for a "together / at once" wait with no time gap check (now stepslint together-wait), and a shared helper.
- Run 5: the verdict taking the wait's own pair, not list[1] and list[2]; a test pinned to the user's complaint ("beside") from the start, written before the first run, instead of "up" only.
- Reading the test's own log key (<test>Log / <test>PrevLog) before saying a log is missing.

## Changes made because of it
- Dev/TestSteps.lua:43 Steps.Num, :63 Steps.Together (secret-safe numbers, pairs born together), checked offline in Tools/offline/teststeps.lua.
- Tools/offline/stepslint.py:56-57 the rules secret-geometry and together-wait, with --selftest cases from q4400 and qfb48.
- Dev/SelfTextStyleTest.lua:84 the verdict needs the 2nd on another side than the 1st (plain, the x is secret); :367 it judges the pair born together.
- Style/SelfTextStyle.lua:619 the fix, and Tools/offline/selftextstyle.lua pins it (row: two combo texts born together beside each other; a second later, other kinds: over you).
- Not made: the queue's missing per-run copy (why q7d39's testQueue_ log was absent is unknown); nothing reads the test's own log key as a fallback yet.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
