# Post-mortem: Respect Blizzard nameplate/name parity
Date: 2026-12-16. Runs: 3 (budget 3), 2 wasted. Ledger: Tools/tests/names-nameplates-mirror.md

## Runs (from the queue's history)
  run 1 qab7a findtabs respect | why test-bug | answers: Q6 the Friendly NPCs line agrees with the game's dropdown on all five choices when its tab is shown | forever DONE pass=25 fail=5 skip=0  WASTED (test-bug)
  run 2 q6742 findtabs respect | why test-bug | answers: Q6 both NPC lines agree with the game's dropdown on all five choices when their tab is shown; the three-line French-length line clears the rows | forever DONE pass=38 fail=1 skip=0  WASTED (test-bug)
  run 3 qf038 findtabs respect | why test-bug | answers: the three-line French-length line on the Enemy tab clears the rows | forever DONE pass=40 fail=0 skip=0

## What went wrong
- q9021 (forever): read the Friendly NPCs line from a tab that wasn't shown. The page refreshes a tab's controls as the tab shows (Options.lua Refresh, StaleTillShown), so a hidden tab's line read stale: 4 FAIL. Not a page fault.
- qab7a (run 1 here): fixed that for the Friendly NPCs tab only; the Enemy tab was then the hidden one: 5 FAIL.
- q6742 (run 2 here): the long-line check ran after the loop had ended on the Friendly NPCs tab: 1 FAIL.
Each run's failure was the same cause, found one tab at a time.

## What would have caught it before the run
Reading Options.lua's Refresh before writing the test: a control in a hidden part is "refreshed as that part shows". That one sentence names every tab-order trap at once. The offline check (followgameupdate.lua) repaints every line by hand, so it could not show it.

## Changes made because of it
- Dev/FindTabsTest.lua respect step: every line is read only after /cine find on its own box has picked its tab (the loop's Find, and the long-line check's own Find before it), so no read depends on which tab the last step left open.
- Not changed: the offline check still repaints lines by hand, so it cannot catch a line that stays stale on a tab a player opens. That would need the stand-in to run the page's own tab-shown refresh; not built.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
