# Post-mortem: Gamepad menu navigation
Date: 2026-12-18. Runs: 8 (budget 3), 0 wasted. Ledger: Tools/tests/gamepad-menu-reach.md

## Runs (from the queue's history)
  run 1 qf7ec padreach  | why first | answers: Q1 unfocusable controls, Q2 stale list, Q3 dead ends/unreached, Q4 below the fold, Q5 Settings panel groups | forever DONE pass=10 fail=2 skip=0
  run 2 qcea1 padreach  | why next-build | answers: Q1 sliders reached by - and +, none unreached; Q4 our scroll frames known to the cursor; step buttons clear of the page | forever DONE pass=8 fail=1 skip=0
  run 3 q5939 padreach  | why missed-state | answers: Q1 no unfocusable control left (the 8 vertical bars), - and + clear of the page and working on a real slider page | forever DONE pass=11 fail=4 skip=0
  run 4 qe03e padreach  | why missed-state | answers: the - and + now sit left of each slider in its row: do they cover anything on Shoulder Cam, Nameplates, Camera Settings, Tint; is the cursor's list read again after 2 s still stale | forever DONE pass=10 fail=0 skip=0
  run 5 q0218 padreach  | why missed-state | answers: do the - and + on the slider ends clear the page on the 8 slider pages (hands-off step, no walking); does ns.OpenOptions show them with the gamepad UI on; does the stale cursor list fix itself after 2 s | forever DONE pass=11 fail=3 skip=0
  run 6 qb016 padreach  | why missed-state | answers: does SmartNavigation:RefreshButtonGroups() called from our code, out of combat, mend a stale cursor list (before and after reads in the log); any blocked line or error from calling it | forever DONE pass=16 fail=0 skip=0
  run 7 q7081 padreach  | why missed-state | answers: does SmartNavigation:RefreshButtonGroups() called from our code, out of combat, change how many buttons the cursor lists, and does it give an error or blocked line; is a stale list there on a second visit to a page (before and after reads in the log); the - and + on the pages that open | forever DONE pass=12 fail=1 skip=0
  run 8 qd482 padreach  | why missed-state | answers: does a page shown again (its show script run 5 times) make exactly one call to the game's rescan; does the cursor's list stay as long or grow; what does one RefreshButtonGroups call cost in ms; any error or blocked line | forever DONE pass=19 fail=1 skip=0

## What went wrong
- Run 3 (q5939): the - and + sat above the slider and covered the row above; the Menu Lab, 25 s offline, would have shown it, and I did not run it.
- Runs 2 and 4 (qcea1, qe03e): passed without reading one slider page. The only slider verdict hung on the user walking to a slider page ("pages read >= 1"). The test depended on the person it was meant to spare.
- Run 5 (q0218): the hands-off step called any visible page "shown"; our open call went back to the Cinematic Overview for 7 of 8 pages, so 7 slider pages were never checked.
- Run 6 (qb016): the page check compared with the last page, not the page asked for (the Buffs & Debuffs shot was the Overview, counted); the stale list did not reproduce, so the probe never ran; the user still had to click Done.
- Run 7 (q7081): every open after Shoulder Cam went back to the Overview, so the stale step read 0 pages and failed (loud, as built); it did answer the question (RefreshButtonGroups 60 to 133 buttons, no error).
- Run 8 (qd482): confirmed one call per five shows, 4.2 ms, but "133 before and 133 after" proves nothing, as the step before had already called it. No page was shown a second time: the open bounce is the blocker.
- Run 9 (q881f): wasted, my test bug: the new `tabs` step assumed ns.ShowKeybindsTab opens the Settings window; it was shut, so nothing was on screen and all 5 verdicts failed. Fixed by opening through ns.OpenOptions.
- Run 10 (q0f9e): 10 pass. Tabs shown a second time make one rescan call each and the list fills (0 to 60, 60 to 133); the list was never stale on a second visit, so it does not show the rescan mends a stale page.
- The register above says 0 wasted (before runs 9 and 10): runs 5 to 8 each answered one thing, but four of them were needed because a step counted a page it had not shown.

## What would have caught it before the run
- The Menu Lab (run 3). Reading the game's source for what makes the cursor rescan (SmartNavigation.lua:260) before run 1: the stale list was in the game's code all along. A page check against the page asked for (not the last page) in the first hands-off step. Calling RefreshButtonGroups in run 1's probe, with its before and after counts.

## Changes made because of it
- Dev/PadReachTest.lua:159 `Shows(asked)`: a page counts only if it is the page asked for; a page that did not open is logged with what is on screen, never counted (used by the sliders step at :555 and the stale step at :582).
- Dev/PadReachTest.lua:582 and :618: the user's browse walk is gone; the stale and rescan steps are hands off. Every step of the test now runs with nobody at the controller.
- Skin.lua:796 `ns.PadRescan` and Options.lua:2491: the fix the probe found (one rescan call per page, tab or icon change), with Tools/offline/padrescan.lua (15 checks).
- Not changed, and why: a kit rule that a test's verdict must name what it counted and fail on zero is already the kit's Verdict; the gap was my steps counting the wrong thing, which a page-identity check in the step fixes. A preflight that runs the Menu Lab before any menu run needs a hook in testqueue.py; not built, since the user's existing "Menu Lab first" memory rule already says it and I broke it.

## Cause
cause: test-bug
