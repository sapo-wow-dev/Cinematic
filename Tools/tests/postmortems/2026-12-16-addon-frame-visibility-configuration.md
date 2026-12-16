# Post-mortem: Addon frame visibility configuration
Date: 2026-12-16. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/addon-fight.md

## Runs (from the queue's history)
  run 1 q326f addonfight  | why first | answers: Q1 scan + counting on a real frame, Q2 row at 6 saved Both, Q3 Theirs/Both no flashes, Q4 back-off and Ours, Q5 dot tooltip lines (needs one hover) | forever DONE pass=21 fail=0 skip=0
  run 2 qfb3e addonfight  | why new-question | answers: Q6 the row on Addons > Conflicts is drawn, its buttons work, nothing covers it; Q7 the dot says the page comes after a /reload when it isn't made | forever CANCELLED by you  WASTED (user-redo)
  run 3 q38af addonfight  | why user-redo | answers: Q6 the row on Addons > Conflicts is drawn, its buttons work, nothing covers it; Q7 the dot says the page comes after a /reload when it isn't made | forever DONE pass=30 fail=0 skip=1
  run 4 qdd81 addonfight  | why new-question | answers: Q8 the buttons read Theirs / Ours / Auto and the footnote line fits; Q7a why the Conflicts page was made at login (logged) | forever DONE pass=31 fail=0 skip=1

## What went wrong
- Run 2 (qfb3e): taken off the queue before it ran (cancelled by the user), requeued unchanged as run 3: wasted, not the test's fault.
- Run 3 (q38af): its reason to exist was Q7 (the "(after a /reload)" hint and the reload step with the page missing). The page was made at login both times, so the step skipped and Q7 stayed open: a run bought for a path it couldn't reach. Knowable before queuing: nothing in the step could make the page missing in a session where it already existed.
- Run 4 (qdd81): needed because the design said "Both = Auto" but the Conflicts page still drew "Both" and an old footnote; found only when I opened the run 3 screenshots, after the code and the page step had been written. Reading the page code (button text, footnote) before run 1 would have put Auto in run 3's step.

## What would have caught it before the run
- Q7: an offline check of the hint text with ns.conflictsPageMade set false/true (the code is two lines); no game run needed.
- Run 4: a pass over every place the pick words are drawn (button, tooltip, dot line, footnote) when the "Auto" naming was decided.

## Changes made because of it
- Tools/offline/addonfights.lua:83-95 (the two "page not made / made" checks): Q7's hint is now pinned offline, so no game run is needed for it. Done in this session.
- Not made: a kit/queue rule that refuses a step whose skip condition is already true at add time (a step's `unreachable = function` that testqueue.py add could not evaluate offline). It would need the kit to run a step's precondition without the game; parked, say so if wanted.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state (runs 3 and 4: a path not reachable in the run, a wording not checked); run 2 user-redo
