# Post-mortem: Nameplates style redesign
Date: 2026-12-11. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/plate-style-page.md

## Runs (from the queue's history)
  run 1 qb86d stylestudio lookc | why first | answers: L1 stage across the page at 274 with the plate inside; L2 cards and settings card over nothing, inside, names whole; L3 sticky held on each tab; L4 Default popped out fits; L6 Smart rows as cards and an opened drawer; L7 no shake | forever DONE pass=100 fail=4 skip=0
  run 2 qd1fb stylestudio lookc | why next-build | answers: L3 the stage held when scrolled (now under the path line over the page's view); L6 the drawer's settings card inside the drawer | forever DONE pass=101 fail=0 skip=0  WASTED (test-bug)
  run 3 qe06e stylestudio lookc | why test-bug | answers: L3 the stage held when scrolled on Auras, Layout, Cast Bars; L8 the Nameplate Style tabs as pills under Interface > Nameplates > Style | forever DONE pass=106 fail=4 skip=0
  run 4 q073c stylestudio lookc | why new-question | answers: L3 why no pin on 4 tabs (stackSpot, scroll, hub, OnShow) and whether a fresh show pins and holds them | forever DONE pass=111 fail=1 skip=0
  run 5 qcb51 stylestudio lookc | why next-build | answers: L3 the stage pinned on every tab and held once past the top (after the sticky session's TryPin) | forever DONE pass=112 fail=0 skip=0

## What went wrong
- Run 1 (qb86d): fair first run, but one of its 4 FAILs was the test's own (it expected part cards on Layout, which keeps its Part list).
- Run 2 (qd1fb, wasted): "0 fail" was hollow. When a preview had no sticky pin the test only logged it, so L3 looked answered when it never ran.
- Run 3 (qe06e): the first honest L3 answer (no pin on 4 tabs), with no reason why. The test checked only *that* the pin was missing, not which of PinParts' needs was missing, so it took a probe run to find out.
- Run 4 (q073c): found the cause (no OnShow as the tab is built; a fresh Hide/Show pins). Its one FAIL was a test bug: "range > 60 must hold" when Auras' stage was still wholly in view at 61.
- The sticky session's own check (q7377, 0 fail) had the same log-not-fail gap, so it didn't flag the 4 tabs either.

## What would have caught it before the run
- Run 2: a verdict for "precondition missing" instead of a log line. Any check whose subject can be absent must FAIL when it is.
- Run 3: logging the precondition's own needs (stackSpot, ScrollFrame, hub, visible) on the first miss, plus one Hide/Show retry. That would have given cause and fix in run 3, with no probe run.
- Run 4's false FAIL: measuring the thing itself ("has the stage's spot gone past the view's top?") instead of a guessed pixel threshold.
- Reading the code: the four tabs build their preview while it's already visible, so OnShow never fires there. StylePopout's own AutoPop already handled that case, and reading it before run 1 would have shown the gap.

## Changes made because of it
- Dev/StyleStudioTest.lua:1004: no pin on a shown preview is now a FAIL, not a log line. Its first wait is up to 1 s.
- Dev/StyleStudioTest.lua:965: on a missing pin, logs every PinParts need, then shows the preview again and logs whether it pinned.
- Dev/StyleStudioTest.lua:997: "held" is judged by whether the stage's spot has passed the view's top, not by scrolled > 60 px.
- Dev/StyleStudioTest.lua:427: the sticky session made the same change to stylestudio sticky (a shown preview with no pin FAILs and logs its stackSpot and parent type).
- Style/StylePages.lua TryPin (the sticky session): the pin is made in OnShow and also when StylePopout runs on an already-visible preview. That was the real fix, confirmed by qcb51.
- Not a kit change: the general lesson ("a check on something that may be absent fails when it's absent") is a rule for test writers, already covered by the /test skill's "make them unable to pass by accident" line. No new kit code would enforce it.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug (run 2's hollow pass, run 4's threshold); run 3 new-question (the cause of the missing pins was unknown)
