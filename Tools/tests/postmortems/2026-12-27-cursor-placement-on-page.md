# Post-mortem: Cursor placement on page
Date: 2026-12-27. Runs: 6 (budget 3), 1 wasted. Ledger: Tools/tests/mouse-gamepad.md

## Runs (from the queue's history)
  run 1 qbb88 freelook padjump padscan padclick | why first | answers: Q1 view jump, Q2 slow start stops it, Q3 what catches the pointer, Q4-Q6 secure right button switching by itself in a fight, Q7 right click ends the turning, Q8 loot by right click | forever DONE pass=6 fail=0 skip=0
  run 2 qbc3c freelook mlmenu mlkey mlwindow padcursor padeffect padclick | why next-build | answers: Q11 right click in a fight, Q12 the key in a fight, Q13 cursor height and size live, Q14 aim help on an NPC, Q15 the four effects, Q16 the start holds still | forever DONE pass=41 fail=13 skip=0  WASTED (test-bug)
  run 3 q95bd freelook mlmenu padcursor padeffect padclick | why test-bug | answers: Q13 cursor height and size live, Q14 aim help on an NPC, Q15 the four effects, Q16 the start holds still | forever DONE pass=40 fail=1 skip=0
  run 4 qa810 freelook padcursor | why next-build | answers: Q13 does the cursor you see move with Cursor height, live or only at a new start | forever DONE pass=6 fail=0 skip=0
  run 5 qb2a8 freelook padwindow padicon padplate | why new-question (the user's three reports) | forever DONE pass=5 fail=2 skip=0
  run 6 q7c86 freelook padplate | why next-build | forever DONE pass=5 fail=0 skip=0

## What went wrong
- Run 2, two steps wasted: they turned CineMode off, and this player's cameras are held to CineMode (Allow outside CineMode off), so Mouse Look refused to start. One check ("the start turned you 0.0 deg") passed for nothing.
- Run 2 also found aim help's 20 yard range picking an NPC too far to talk to: ours, a guessed value.
- Run 3: the drawn cursor did not follow CursorCenteredYPos while turning, though GetCursorPosition said it did. Run 2 would have shown it, had its step run.
- Runs 5 and 6 came from play, not the plan: no run had pointed at a nameplate or watched the effect with a window open. Every logged click was on a body or on nothing.

## What would have caught it before the run
- The rehearsal with the player's own setting (cameras held to CineMode) fails at once on the old steps.
- A step that stops when the feature it measures isn't on.
- The drawn cursor: only the player's eyes; no offline check can.

## Changes made because of it
- The rehearsal runs with cameras held to CineMode: Tools/offline/freelookkit.lua:71.
- The steps stop with Mouse Look's own reason when it doesn't come on: Dev/CursorDriverTest.lua:1609.
- Aim help keeps the player's own range, pinned: Tools/offline/mouselook.lua:367.
- Engine rule forever.mouselook.centered-height-live (GetCursorPosition is no proof of where the cursor is drawn): Tools/engine/rules/ui-frames.lua:1121.
- A window open with the effect on, the pick with a target held and the cursor by the pick are pinned: Tools/offline/mouselook.lua. padplate clicks on nameplates in game.

## Cause
cause: test-bug
