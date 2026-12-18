# Post-mortem: Section border mockup
Date: 2026-12-18. Runs: 4 (budget 3), 2 wasted. Ledger: Tools/tests/left-list-section-end.md

## Runs (from the queue's history)
  run 1 qc809 listfold sectionend | why first | answers: Does menu.PaintEnd draw one hairline under the last line of the open section on the game's real list, and none with no section open? | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 2 q1e90 listfold sectionend | why test-bug | answers: Does the mark land under the last drawn line (Scripts) and is it gone with no section open? | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 3 q0a4b listfold sectionend | why test-bug | answers: Is the mark gone when Profiles is shown and Camera folded? | forever DONE pass=2 fail=0 skip=0
  run 4 q5021 listfold sectionend | why next-build | answers: Q3: does the mark end 6 past the longest name, short of the list edge, at alpha 0.12 on the real list? | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Run 1 (qc809): the step expected the mark under Auto Cams, the section's last child. On the real list Auto Cams opens its own Scenes/Triggers/Scripts, so the last drawn line is Scripts. The code was right, the test's expectation was wrong.
- Run 2 (q1e90): the step run alone never ran step 1, so `lines.page` was nil and the "no mark with no section open" half was skipped silently; the run passed with half the check.

## What would have caught it before the run
- Run 1: the mock and the offline stand-in both had Auto Cams with no children. The real tree (Tools/offline/listguides.lua builds its own) was not read for Camera's lines before the step was written; reading the registered subcategories first (Options.lua) shows Auto Cams has three.
- Run 2: a step that reads state set by step 1 passes when run alone with half its verdicts missing. A skipped half was not a visible SKIP.

## Changes made because of it
- Dev/ListFoldTest.lua:365: the sectionend step finds the lines itself when run alone (`if not lines.page then Find() end`), so a keyed single-step run no longer drops the Profiles half.
- Dev/ListFoldTest.lua:388: the step follows open lines down to the last one DRAWN instead of assuming the last child.
- Tools/offline/listguides.lua: 8 section-end checks (line, bottom edge, length to the longest name, alpha 0.12, folded, another section, own line, another addon) run on the stand-in before any in-game run.
- Not done: running the in-game step in Tools/offline/listclick.lua. Tried "listfold 1 2 3 4 5 sectionend": its stand-in has no label widths or alpha, so it gives 2 false FAILs (alpha 1, right 100 vs 6). It would need that stand-in to lay out labels (GetLeft, GetStringWidth) like Tools/style-lab/frames.lua.
- Still open for a later test: a step that skips half its verdicts should say SKIP for that half, not pass silently (kit change, Dev/TestKit.lua).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
