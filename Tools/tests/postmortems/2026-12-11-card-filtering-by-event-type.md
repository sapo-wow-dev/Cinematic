# Post-mortem: Card filtering by event type
Date: 2026-12-11. Runs: 8 (budget 3), 2 wasted. Ledger: Tools/tests/card-events-tab.md

## Runs (from the queue's history)
  run 1 q3370 cardevents layout pick spots | why first | answers: Do the spot groups lay out with their tiles inside and nothing over them; does the Top bar's group pick all 4 types, say Mixed, and set 70% on all; does Screen center show Size; does a tile go back to one type with its line; do the old layout and pick steps still pass with the new tile layout | forever DONE pass=0 fail=3 skip=0  WASTED (setup)
  run 2 q4dcc cardevents layout pick spots | why setup | answers: Do the spot groups lay out with their tiles inside and nothing over them; does the Top bar's group pick all 4 types, say Mixed, and set 70% on all; does Screen center show Size; does a tile go back to one type with its line; do the old layout and pick steps still pass with the new tile layout | forever DONE pass=17 fail=0 skip=0
  run 3 q88cf cardevents spots | why next-build | answers: Do the tabs stay put between a spot and a type; does the wider Font dropdown show its whole name; do the spots checks still pass | forever DONE pass=11 fail=0 skip=0
  run 4 q7d6c cardevents layout pick spots which find | why missed-state | answers: groups in the mockup's rows; panel header/chips/slider row clear; list holds only the scope's cards with situations clear of chips; Show which cuts to Kill streak; a flashed or found row picks its type | forever DONE pass=25 fail=1 skip=0  WASTED (test-bug)
  run 5 q3240 cardevents which | why test-bug | answers: Does Kill streak's row chip say Own: Letterbox scale once the rows are read again? | forever DONE pass=5 fail=0 skip=0
  run 6 q04e3 cardevents arrowhover | why new-question | answers: Does the hovered type arrow brighten with no blue box under it? | forever DONE pass=1 fail=0 skip=0
  run 7 qff0e cardevents layout | why new-question | answers: Does the panel show no fill, only a thin edge, with its parts still clear? | forever DONE pass=7 fail=0 skip=0
  run 8 q14e2 cardevents all | why new-question | answers: Does All card types pick every type, show Font alone, clear on the page, and set one font on all 10 types? | forever DONE pass=7 fail=0 skip=0

## What went wrong
- Run 1 (q3370, 0/3, wasted): the game loaded another session's half-saved Options.lua, which didn't parse, so the
  addon stopped at login and no page was built. Nothing in this session's change was tested.
- Run 4 (q7d6c, 25/26, wasted on one check): the which step set Kill streak's own Letterbox scale with the Events tab
  already open, then read its row's chip. The rows' chips only read again on a kit Refresh, so the chip said
  "Ticker" alone. A player sets it on the Card Style tab, and coming back to Events refreshes. A test bug, not a page
  bug; run 5 (q3240) re-ran the step after the test refreshed by hand.
- Run 3 was fine on its own terms, but the build it proved didn't look like the mockup (the user: "this doesnt really
  look like your mock up"), and run 4 had to cover the rebuild. Not a test cause: the build should have been compared
  with the mockup side by side before queueing.
- Runs 6-8 were each a new ask from the user (the arrow's hover box, the panel's fill, All card types): one short
  step each, nothing wasted.

## What would have caught it before the run
- Run 1: a parse check on the checkout's changed Lua files at queue time (luacheck flags E011 in a second).
- Run 4: the kit refreshing the open Settings page after r:Set, as a player's page does when they come back to it.
  Offline, cardspots.lua read the chips through its own stand-in and couldn't see the stale chip.
- Run 3's look: putting the Menu Lab drawing of the page next to the mockup before queueing (no kit change; a habit).

## Changes made because of it
- Tools/testqueue.py:406 `syntax_problem()`, called by `add` at Tools/testqueue.py:1193: a changed .lua file that
  doesn't parse (luacheck E0 codes) refuses the queue with the file and line. Proved both ways: a probe file with
  `local x = (` refused (E011), the clean tree let through; testqueue selftest all pass. New untracked files aren't
  in `git diff HEAD`, so they aren't checked.
- Dev/TestKit.lua:622 Run:Set: with Settings open, one kit Refresh the next frame (coalesced however many sets),
  so controls read what the test set, as a player's page does. Offline kitbatch1 and addonkittest pass; not yet run
  in game (the which step still refreshes by hand, so its next run proves both).

## Cause
cause: setup
