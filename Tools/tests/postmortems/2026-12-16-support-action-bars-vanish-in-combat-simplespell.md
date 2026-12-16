# Post-mortem: Support: action bars vanish in combat (SimpleSpellEfficiency)
Date: 2026-12-16. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/addon-clash.md, Tools/tests/why-changes.md

## Runs (from the queue's history)
  run 1 q56a1 whychanges  | why first | answers: Q1 hooks on an action bar clean through a fight; Q2 callers named from real stacks; Q3 docked level and covering nothing; Q4 a fight called and the row marked; Q5 its cost | forever DONE pass=13 fail=3 skip=0
  run 2 q4e38 whychanges  | why new-question | answers: Q2 callers named right from real stacks; Q4 a stand-in fight called and its row marked; Q3 the list scrolled to the row, its buttons covering nothing | forever DONE pass=15 fail=0 skip=0
  run 3 q0df4 addonclash 1 2 3 | why new-question | answers: Does the finder name the stand-in from the game's real stack form after the fix; Theirs lets go with no flips; Ours fades with no flash | forever DONE pass=2 fail=7 skip=1  WASTED (test-bug)
  run 4 q1bbd addonclash 1 2 3 | why test-bug | answers: Does the finder name the stand-in from the game's real stack form after the fix; Theirs lets go with no flips; Ours fades with no flash | forever DONE pass=12 fail=0 skip=0

## What went wrong
- Run 1 (q56a1) found a real bug, not a test fault: the game writes stack lines as "[Interface/AddOns/X/F.lua]:50:", every offline stack was written without the brackets, so the clash finder's and the new log's name reading passed offline and named no one in game. That bug had been live since v2.1.51 (B67).
- Run 3 (q0df4) wasted: the test picked PlayerFrame first, whose alpha reads secret (the health curve draws it), so no put-backs could be counted. The test's Fit check did not look at curveDrawn or a secret read, and rule forever.alpha.secret-sticks was already known.

## What would have caught it before the run
- Run 1: an offline stack copied from a real log (one is in Tools/tests/logs, q7d46) instead of one typed by hand. Run 3: Fit asked for the entry's own facts only; a one-line read of the frame's alpha (plain, not secret) and the curveDrawn flag, as the Why panel already does.

## Changes made because of it
- Engine rule forever.debugstack.line-format-brackets (Tools/engine/rules/ui-frames.lua, before forever.totemframe.place-under-portrait): the stack line format, with the failing and working pattern.
- Conflicts.lua OwnerOf (~line 306) and UI/WhyChanges.lua WhoOf (~line 153) read the bracketed form.
- Tools/offline/addonclash.lua (top) and Tools/offline/clashownermatrix.lua (new "file" dimension: brackets, bare, string) use the game's form, and fail on the old code.
- Dev/AddonClashTest.lua Fit: skips curveDrawn and secret-alpha frames; PlayerFrame no longer first in PREFERRED.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: game-fact (the stack line format), then test-bug (run 3)
