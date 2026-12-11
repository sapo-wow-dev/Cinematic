# Post-mortem: Style previews can't pin under the path bar
Date: 2026-12-11. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/heal-vision-preview.md

## Runs (from the queue's history)
  run 1 qbc60 hvpreview scroll | why new-question | answers: is the Heal Vision preview held under the path bar at a usable size, nothing over its card, back on its page after? | forever DONE pass=8 fail=1 skip=0
  run 2 q7773 stylestudio sticky | why new-question | answers: does every Style page's preview now hold under the path bar as you scroll, at a usable size, nothing over it, back after? | forever DONE pass=152 fail=17 skip=0
  run 3 qb414 hvpreview scroll | why next-build | answers: is the room the card's height and the page length unchanged after, on Heal Vision? | forever DONE pass=10 fail=0 skip=0
  run 4 q7377 stylestudio sticky | why next-build | answers: is the room the card's height and the page length unchanged after, on every Style page? | forever DONE pass=136 fail=0 skip=0

## What went wrong
- Runs 1-2 were each queued as a separate test (Heal Vision, then every Style page) on the same build, so the queue counted 2 runs where one round would have done; the budget of 3 ran out on the rerun of the fix.
- A real bug, caught by the run's own check (room = card's height): the room the held preview leaves was set in two places, Place (changed) and the preview's OnSizeChanged hook in WidePreview (missed: it still closed to 1 px). Not a wasted run; the fix needed a second round.

- Runs 5-7 (added later): run 5 (qa33f) checked the lazy-tab pin fix (found by another session; my sticky step had logged a pinless preview as "none showing"). It failed twice on my own test bugs: a fixed 0.4 s wait on a heavy page, and a guessed "scrolls >= 60 holds". Run 6 (q7102) turned up a real 1-3 px drift in the page length that the ±2 px tolerance had hidden. Run 7 (q1ed2): 176/176.

## What would have caught it before the run
- Grepping for every writer of the thing being changed (`stackSpot` + `SetHeight`/`SetSize`) before the first run: StylePages.lua had three, I changed one. Reading the code, not the sim (the sim has no settings frames).

## Changes made because of it
- Style/StylePages.lua:2017 `HeldRoom`: one answer for the room, used by Place and the OnSizeChanged hook, so they can't disagree again.
- Dev/StyleStudioTest.lua:371-378 `ns.DevPinBack(r, preview, label, range)`: checks the page's scroll range comes back to what it was after a hold, on Heal Vision (hvpreview scroll) and every Style page (stylestudio sticky). The 1312/2090 px page lengths would have failed it.
- Dev/StyleStudioTest.lua sticky step: a shown preview with no pin is a FAIL (it used to be logged as "none showing"). The hold is expected exactly when the spot has gone past the view's top (line 469), not by a guessed scroll length.
- Dev/StyleStudioTest.lua:374 `ns.DevPinSettled`: waits on ns.StickyPreviewMoving instead of a fixed sleep (also used by hvpreview scroll).
- Style/StylePages.lua:2045/2070 SetRoom sets the page length from its length at the lift; DevPinBack's tolerance is 1 px, logged to two decimals.
- Not changed: queuing two tests of one round counts as two runs. Queue both in one `add` if the queue allows it; it doesn't today (one test per add). Needs a testqueue.py change: an `add` with several tests counted as one run. Left to /test-retro.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
