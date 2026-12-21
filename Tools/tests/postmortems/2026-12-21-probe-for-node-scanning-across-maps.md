# Post-mortem: Probe for node scanning across maps
Date: 2026-12-21. Runs: 20 (budget 3), 3 wasted (test-bug 2, stopped 1). Ledger: Tools/tests/second-map.md

## Runs (from the queue's history)
  run 1 q1f2c secondmap  | first | Q1-Q4: a second minimap draws, hears dots, shares zoom | DONE fail=1 skip=2
  run 2 q97dc dotsonlytest  | next-build | Q6: dots only, in place | DONE pass=6
  run 3 q587a dotsonlytest  | next-build | Q7, Q8: turn-in ? and walking dots | DONE pass=6
  run 4 qc53e copydots  | next-build | Q10, Q11 | DONE fail=2  WASTED (test-bug)
  run 5 q5e54 copydots  | test-bug | Q10, Q11 | DONE pass=3
  run 6 qa5b6 copydots  | new-question | Q13, Q14 | STOPPED  WASTED (stopped)
  run 7 qe9f5 copydots  | test-bug | Q13, Q14 | DONE pass=4
  run 8 qb9e2 copydots  | next-build | Q15 real dots over the copy | DONE pass=2
  run 9 qdc67 copyplay  | new-question | Q17, Q18, Q12 | DONE pass=3 skip=1
  run 10 q3af1 copypad  | new-question | Q16 gamepad | DONE pass=2 skip=1
  run 11 qa9e5 copycursor  | new-question | Q19 | DONE fail=1
  run 12 q8973 copyplay npc play  | next-build | Q20 the pause | DONE pass=4
  run 13 q40ba copyplay areas  | missed-state | Q18 quest areas | DONE pass=1
  run 14 qcd7a copyplay areaon  | new-question | Q21 tracking left on | DONE pass=2
  run 15 q0a4e copyplay areamine  | new-question | P1-P9 our own quest area | DONE pass=2
  run 16 q0cd2 copyplay ping  | new-question | Q22-Q24 a ping for every dot | DONE pass=8
  run 17 q5530 copyplay ping  | next-build | Q25-Q27 filters and kinds | DONE pass=11
  run 18 qec05 copyplay pingmany  | missed-state | Q27 two wanted nodes | DONE pass=3 fail=1
  run 19 q1fb1 copyplay row  | next-build | the dev-only box | DONE pass=4 fail=1  WASTED (test-bug)
  run 20 q3a05 copyplay row  | test-bug | the dev-only box, window closed | DONE pass=5

## What went wrong
- The goal grew with each answer (dots only, then a copy, then quest areas, then pings, then filters, then a switch), so every
  run was reasonable and the session still ran 20. No run was planned as the last one; the ledger's plan tree was written for
  the next step each time, not for the whole goal.
- Run 4: the pointer rested on an action bar button (25 passes cut), the player did not walk, and the copy had no saved place
  to draw before a first pass.
- Run 6: the hover wait slept inside its check (called under a pcall), so it ended with no data; the offline stand-in never ran
  the check.
- Runs 2 and 3 tried dots-only, which did not answer the user's goal (a scan that can run all the time); the goal should have
  been restated before building.
- Run 13 and run 18 were knowable: the quest area blinking is the sweep turning Track Quest POIs off, readable in the code, and
  run 17 had one wanted node because the user was moving, with no step that made them stand still with two nodes.
- Run 18 failed its own verdict: it counted pulses 10 seconds after the ping, when they last 3 seconds.
- Run 19 failed because the test waited for a scan pass with the Options window open; the scan waits for the minimap to be faded,
  and the window shows it. This was in the code (the pass needs `FadedNow`).
- The first two attempts to queue run 19 were refused or silently missed: the ledger has Windows line endings, so a text insert
  for the required reevaluation matched nothing, and I reported it as queued before reading the queue's answer.

## What would have caught it before the run
- Writing the whole goal, with a "done when" list, into the ledger at the first run, then checking each new request against it.
- Reading the code for every gate on the thing a test waits for (here `FadedNow` and `NotReady`) before writing the wait.
- A step for each state the answer depends on (standing still, two nodes) written together with the step that needs it.
- Reading a queue command's own output before telling the user it is queued.

## Changes made because of it
- Dev/MinimapCopyTest.lua:20: the test asks to move the pointer off a button before scanning.
- Dev/MinimapCopyTest.lua (Hover): the wait holds by the clock, never r:Sleep inside a check.
- Dev/MinimapCopy.lua:221: pings follow the sweep's own verdict (quest, known spot, target, kinds from the player's ticks), so
  the copy cannot ping a quest ? again; UI/NodeSweep.lua:594 hands it that verdict (dev hook, nil-checked).
- Dev/MinimapCopyTest.lua:326: the pulse count is read the moment of the ping, not after it has faded.
- Dev/MinimapCopyTest.lua:642: the row step closes the Options window before waiting for a pass, and says why.
- Engine rules, Tools/engine/rules/ui-frames.lua:1095, 1108, 1134, 1148, 1162, 1332: no second minimap; alpha zero keeps dots;
  a dot is heard only while the minimap takes the mouse; one game ring at a time over the copy; the quest area frame and its arc;
  hiding the blob outline. A later session that asks "can a second minimap scan" finds the answers without a run.
- Not made (needs a decision): `Tools/testqueue.py add` could read the ledger with either line ending and print the missing
  section's exact text; and its refusal should be shown as the first line of the add's output. Neither is built.

## Cause

cause: planning. The goal was restated one question at a time instead of once up front, and three runs were wasted by test
mistakes that the code already showed (a wait with no check of its gate, a late count, a window left open).
