# Post-mortem: Name style warning
Date: 2026-12-10. Runs: 4 (budget 3), 2 wasted. Ledger: Tools/tests/name-style-off-warning.md

## Runs (from the queue's history)
  run 1 q1c78 namesoffwarn full | why first | answers: Q2: the popup shows in game, readable, Turn off / Keep work; Q3: the Name Style page's note shows after Turn off, overlaps nothing, hidden on again | forever DONE pass=7 fail=2 skip=0  WASTED (test-bug)
  run 2 qb8f7 namesoffwarn full | why test-bug | answers: Q2: Keep / Turn off work when clicked; Q3: the Name Style page's note shows after Turn off, overlaps nothing, hidden on again | forever DONE pass=17 fail=0 skip=0
  run 3 q2497 namesoffwarn  | why new-question | answers: Q3: what's missing shows where the player looks: the off card with Name Style off, the page's note with the Names icon off, overlapping nothing | forever DONE pass=14 fail=1 skip=0  WASTED (test-bug)
  run 4 q033b namesoffwarn full | why test-bug | answers: Q3: the page's note visible and clear with the Names icon off; confirm Q2/Q3 end to end before the commit | forever DONE pass=23 fail=0 skip=0

## What went wrong
- Run 1: the test never found the popup's buttons. ns.PopupVisible returned the game dialog's NAME (StaticPopup_Visible returns name, frame; `a and f(x) or nil` kept only the first), while the gamepad branch returned the frame. The offline stand-ins all returned one value, so the offline kit run passed.
- Run 2 (not wasted, but avoidable): the page's note was built where the page's off card covers it whenever Name Style or Enable Style is off. The skill's menu rule ("no off card over it", ns.PageOffCardWanted) said to check that; I didn't before building. The verdict used IsShown, so it passed; only the shot showed it.
- Run 3: step 3 opened the page right after step 2 closed the settings window, and the window came up on the Cinematic page. The note step had nothing to look at.

## What would have caught it before the run
- Run 1: reading Blizzard's StaticPopup_Visible (Blizzard_StaticPopup/StaticPopup.lua:179) before trusting ns.PopupVisible's result; stand-ins shaped like the game's API.
- Run 2: ns.PageOffCardWanted("Name Style") with the switch off, in the offline test, before the first queue; IsVisible, not IsShown, in every "shows" verdict.
- Run 3: checking ns.ShownOptionsPage() after every ns.OpenOptions in a test.

## Changes made because of it
- QoL/Reload.lua:507: ns.PopupVisible returns the game's dialog frame, as its gamepad branch does.
- Tools/offline/reload.lua:209, Tools/offline/reloadreason.lua:24, Tools/offline/loadparts.lua:126: stand-in StaticPopup_Visible returns name, frame like the game, so a caller keeping only the first value fails offline.
- Tools/offline/namesoffwarning.lua:76: the off card's line checked offline with the switch off.
- Dev/NamesOffWarnTest.lua:28: Open checks ns.ShownOptionsPage() and opens again, failing loudly. Not yet a kit helper: Dev/TestKit.lua carries another session's uncommitted work, so a shared `Kit.OpenPage(r, name)` (open, check ShownOptionsPage, retry) is left for a session that can commit that file cleanly.

## Cause
cause: test-bug (runs 1 and 3), missed-state (run 2: the off card)
