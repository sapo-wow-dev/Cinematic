# Post-mortem: Remove tab, static style
Date: 2026-12-18. Runs: 5 (budget 3), 2 marked wasted by the queue (see the note under Cause). Ledger: Tools/tests/plate-style-tab-removed.md

## Runs (from the queue's history)
  run 1 q98ce alwaysrule  | why first | forever DONE pass=6 fail=2 skip=2 (the 2 fails: Shoulder Cam on a mount, the minimap fade; not plates, cause not looked into)
  run 2 q25c2 platematch stylepage | why next-build | forever DONE pass=9 fail=4 skip=0
  run 3 q96a4 stylegameoff  | why next-build | forever DONE pass=32 fail=0 skip=0  (marked WASTED (test-bug) by the queue: see Cause)
  run 4 q1b23 platematch stylepage | why test-bug | forever DONE pass=12 fail=1 skip=0  (marked WASTED (test-bug))
  run 5 q8c29 platematch stylepage | why test-bug | forever DONE pass=13 fail=0 skip=0

## What went wrong
- Run 2: Dev/PlateMatchTest.lua's stylepage step had not run since 2026-11-25. The Style page's look moved to a Style tab on the Nameplates page and its layout to one column on 2026-12-11 (5a57ca8b); the test was never run after it. The first run after that found the window on the Nameplates Show tab and the preview missing. What made the first open miss the preview is not known: run 4 found it with no fallback needed.
- Run 4: after the preview was found, one check, "the editor right of the preview", still expected the layout from 2026-11-25. The editor is now under the preview. A stale expectation, not a bug.
- Run 3 was fine (32 pass); the queue marked it wasted only because run 4's --why said test-bug, and it counts the run before.
- Runs 1 and 3 were queued at the same time as run 2, but the queue only took the first add without a --why; two more adds were refused until a --why was given, which cost three tool calls and no game time.

## What would have caught it before the run
- Running platematch stylepage in game when 5a57ca8b landed, or any offline check of where the editor sits. Offline has no real layout (ns.noRealLayout), so the layout check was a SKIP there and could never catch it.
- Reading the page's own layout code once before queueing: the 2026-12-11 commit message says the look is now a Style tab.

## Changes made because of it
- Dev/PlateMatchTest.lua (stylepage, ~line 649-661): logs whether the preview is up after ns.OpenOptions and, if not, asks for the tab by name (ns.ShowHubPage) and logs the result, so a missing preview says which step missed.
- Dev/PlateMatchTest.lua (~line 752-760) and Tools/offline/platematch.lua (~line 259): the editor check now expects the editor under the preview; the offline check names the new verdict.
- Not done: a queue warning when a test's last passing log is older than the commits that touched its page. It would need testhistory.py to map a test to its files (the Define `files` list) and compare dates with git log; not built.

## Cause
cause: missed-state (a test not run since a page moved; its layout check offline can only SKIP). Note: the queue's "wasted" marks on runs 3 and 4 follow from --why test-bug on the next add; run 3's result was good.
