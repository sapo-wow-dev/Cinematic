# Post-mortem: Raid/party frames control redesign
Date: 2026-12-20. Runs: 9 (budget 3), 2 wasted. Ledger: Tools/tests/party-raid-cards.md

## Runs (from the queue's history)
  run 1 q9275 groupcards  | why user-redo | answers: Q2 to Q5 on retail: cards in the real window, frames found in a follower dungeon, Always/Never on them, why line | retail DONE pass=12 fail=4 skip=0  WASTED (test-bug)
  run 2 qe5c1 groupcards  | why test-bug | answers: Q2 party picks, Q4 Always/Never on the found frames, Q5 the reason line | retail DONE pass=20 fail=0 skip=0  WASTED (test-bug)
  run 3 q612f groupcards solo group | why test-bug | answers: Q5 the Showing now line shows with CineMode on, Same as raid ticked and unticked | retail DONE pass=6 fail=0 skip=0
  run 4 qf4f4 groupcards  | why next-build | answers: Q7 the Edit Mode write works and applies, Q8 a preset refuses, Q9 the tick's warning Cancel/Accept, Q10 Heal Vision line gate, Q11 the ? reason, Q12 layout with nothing over it | retail DONE pass=28 fail=0 skip=0
  run 5 qdb80 groupcards solo own parts | why next-build | answers: Q13 the unused party page reads clearly and nothing overlaps; Q14 the second switch flips separate settings both ways | retail DONE pass=23 fail=0 skip=0
  run 6 qbc6e groupcards solo own parts | why next-build | answers: Q15: layout I draws with nothing over it, both ways of the second switch | retail DONE pass=23 fail=0 skip=0
  run 7 q132d groupcards solo ask own parts | why new-question | answers: Q16 and Q17 on Forever: tabs, pickers fit, a pick takes the page along | forever DONE pass=18 fail=0 skip=1
  run 8 q4b6d groupcards solo ask | why next-build | answers: Q19 on a built-in layout the picker refuses at the click, no popup | forever DONE pass=28 fail=0 skip=0
  run 9 q0d3f groupcards solo own | why next-build | answers: Q16 and Q17: Shared/Separate in the real game on Forever | forever DONE pass=30 fail=0 skip=0

## What went wrong
- Run 1: the test assumed Same as raid frames was unticked (the default is ticked) and read a secret alpha.
- Run 2: the reason check ran with CineMode off and passed with nothing to check.
- Runs 5 to 9: the page was built and run, then redrawn after the user saw it (layouts D, I, J). The text-heavy layouts should not have got as far as a build.
- Not runs, but waits: two queue refusals because the test's first step was keyed `solo`.

## What would have caught it before the run
- Runs 1 and 2: setting the state in the test (now done) and an offline walk that fails a check with nothing to check.
- Redesigns: a mock with no explanatory sentences offered first; the user's rule is that long text means the menu isn't intuitive.
- Queue refusals: not naming an ordinary step `solo`.

## Changes made because of it
- Dev/GroupCardsTest.lua:169: the step is `cards`, so `ask` and `own` can be queued alone.
- Dev/GroupCardsTest.lua:224: the `ask` step checks a built-in layout refuses with no warning.
- Tools/offline/partytagmatrix.lua:111: every refusal is known before the picker asks.
- Memory note menus-no-explaining-text: controls and tooltips, no sentences on a settings page.

## Cause
cause: user-redo
