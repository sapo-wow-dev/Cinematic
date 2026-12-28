# Post-mortem: Addon page auto-detection plan
Date: 2026-12-28. Runs: 4 (budget 3), 2 wasted. Ledger: Tools/tests/addon-daylightpolestar.md

## Runs (from the queue's history)
  run 1 q3b12 daylightpolestar  | why first | answers: Q1 hide and come back together; Q2 stays hidden against DaylightUI's fade; Q3 mouse on the flyout tab; Q4 guide back in its own window | forever CUT-OFF  WASTED (cut-off)
  run 2 qfad2 daylightpolestar  | why setup | answers: Q1 hide and come back together; Q2 stays hidden against DaylightUI's fade; Q3 mouse on the flyout tab; Q4 guide back in its own window | forever DONE pass=21 fail=0 skip=1  WASTED (test-bug)
  run 3 q8a5c daylightpolestar  | why test-bug | answers: Q1 the flyout tab hides and comes back with the box; Q2 stays hidden while DaylightUI's fade is moving; Q3 the mouse on the hidden tab brings the box back | forever DONE pass=15 fail=2 skip=0
  run 4 q0d85 daylightpolestar hide | why next-build | answers: Q2 the box, guide and tab stay hidden while DaylightUI's fade is moving | forever DONE pass=12 fail=0 skip=0

## What went wrong
- Run 1: the setup turned on DaylightUI and Polestar but not DaylightUI_Quests or Polestar's guide packs, so no guide opened.
- Run 2: ready() didn't ask for the docked buttons (no flyout tab), and DaylightUI's fade never moved, so "stays hidden" proved nothing.
- Run 3: useful, it found the real bug.

## What would have caught it before the run
- Runs 1 and 2: rehearsing the test on a stand-in plugin with each part missing (written after run 2: Tools/offline/daylightpolestarkit.lua).
- The bug itself: the game log of runs 1 and 2 already said "let be for 5 s at a time", but read_log.py didn't print it.

## Changes made because of it
- .claude/skills/test/read_log.py:27: prints the fight meter's "let be" lines with every log.
- Dev/DaylightPolestarSupportTest.lua: counts the other addon's alpha writes and fails when there were none.
- Tools/offline/heldjoin.lua: 100 writes in a second must not let the box go, and does without the fix.

## Cause
cause: test-bug
