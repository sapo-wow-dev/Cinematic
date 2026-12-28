# Post-mortem: Unloading QoL settings redesign
Date: 2026-12-28. Runs: 3 (budget 3), 1 wasted. Ledger: Tools/tests/qol-page.md

## Runs (from the queue's history)
  run 1 q7b51 qolpage  | why first | answers: Q1 pages look right with the game's art; Q2 Menu Wheel ring draws; Q3 Wheels off kills the keys; Q4 helpers follow their own switches; Q5 Open the map; Q6 own save after the update | forever DONE pass=54 fail=0 skip=0
  run 2 q1200 qolpage leave late row works wheels | why next-build | answers: Q7: turned on late with no reload, does everything come up, nothing blocked, and how many ms does the click take; Q8: off and on again by its row, gone and back at once | forever DONE pass=38 fail=0 skip=0  WASTED (user-redo)
  run 3 qfc6f qolpage leave late row page | why user-redo | answers: Q9: the page's very first open by a click on its row: every switch in sight drawn as it's set, not plain white | forever DONE pass=31 fail=0 skip=0

## What went wrong
Run 3 was avoidable, not run 2 (it settled Q7 and Q8). The Quality of Life page's switches were plain white on its first
open since run 1; the user found it. Step page of run 1 called ns.lowHealthKit.Refresh() before its shot, which painted
them, and no step looked at the page as a click leaves it.

## What would have caught it before the run
Offline: each view opened by its own click, nothing refreshed, every switch in sight compared with its setting.

## Changes made because of it
- Tools/offline/viewfirstopen.lua: that check, for all five views, made by the click and made ahead (fails on the old code).
- Dev/QolPageTest.lua:176, :191: Painted, and a shot, right after the click; the Refresh before the shot taken out.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
