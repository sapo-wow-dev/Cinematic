# Post-mortem: Roll vision in-game assets
Date: 2026-12-21. Runs: 10 (budget 3), 2 wasted. Ledger: Tools/tests/roll-look.md

## Runs (from the queue's history)
  run 1 q8a60 rolllook  | why first | answers: Q1 the loot roll atlases exist, Q2 the parchment and tray draw under the words, Q3 the cast bar sits clear, Q4 Plain is unchanged | forever DONE pass=9 fail=3 skip=0  WASTED (test-bug)
  run 2 q336e rolllook  | why test-bug | answers: Q3 the cast bar sits clear on live cards at text 100% and 140%, Q4 Plain is unchanged | forever DONE pass=10 fail=2 skip=0
  run 3 q2706 rolllook  | why next-build | answers: Q3 the small card's words stay clear of the tray at text 100% and 140% | forever DONE pass=12 fail=0 skip=0
  run 4 q40c4 rolllook  | why missed-state | answers: Q6: ticking the boxes changes the preview with no error | forever DONE pass=3 fail=0 skip=0
  run 5 qf109 rollmock  | why new-question | a mock of the quest-window look | NOT-A-KIT-TEST  WASTED (setup)
  run 6 q928c rollmock  | why setup | the same mock | DONE (mock, no checks)
  run 7 q2766 rollmock  | why next-build | three layouts beside the drop popup | DONE
  run 8 q88e4 rollmock  | why new-question | mock B after each roll click | DONE
  run 9 qb2b4 rolllook  | why next-build | B built | DONE pass=18 fail=0
  run 10 q20ea rolllook | why next-build | the iron inside the card, solid | forever DONE pass=2 fail=0

## What went wrong
- Run 1: no card came up; the test didn't set outsideCineRoll with CineMode off.
- Run 2: two FAILs from the test asking for the border before the pick (it also found a real 140% overlap).
- Run 4: ticking Classic on the page threw. Runs 1-3 and the offline check set the value in code and then called
  RefreshRollStyle, so none took the player's path. The user hit the error.
- Run 5: the mock was a new .lua file and toc line; a /reload did not load it.
- Run 6: the mock copied today's card once, then the card moved on during the shot's settle.
- Run 9's shots had a backing behind the cards, so the see-through card under black boxes didn't show;
  the user saw it in play.
- The quest-window look was first shown as an offline composite, which the user rejected.

## What would have caught it before the run
- Run 1: an offline walk of the test counting cards with CineMode off (it showed 0 without the setting).
- Run 4: clicking the real box in the test, or redrawing offline before the refresh call.
- Runs 5 and 6: putting throwaway code in a file the game already loads, and having the mock follow the card
  until each shot.

## Changes made because of it
- .claude/skills/test/SKILL.md, after "A menu change": settings are changed by clicking their control.
- Tools/offline/rolllooks.lua "switched to ... live": redraws without RefreshRollStyle.
- Dev/RollLookTest.lua step "switch": ticks the boxes on the Style tab.
- Visions/RollWindow.lua FillCard (dressedClassic); Tools/errors/known.lua rollcard-look-switch-parts-missing.
- The CineMode line (run 1) is already in the skill; the test now sets outsideCineRoll.
- Run 10: Dev/RollLookTest.lua step "iron" shoots the cards against the world, no backing.
- Runs 6-9: the mock lived in Dev/RollLookTest.lua (already loaded) and followed the card with OnUpdate.
  No kit change: the memory note new-files-reload.md already covers new files.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state

Runs 17 and 18 (the tabbed black menu): run 17 passed, but its shot showed the Card tab's pictures small and top-aligned, which no check measures; run 18 fixed the scale. Change: the shot was opened before calling it done (memory review-every-shot); the offline render has no real art, so a picture's size in its tile is only judged in game.

Runs 13 to 15 (the rebuilt menu and the cast bar timer):
- Run 13: Try it failed on the first press after a /reload. The roll window's own first Hide ran OnHide and ended the hold. The offline stand-in runs no OnHide, so the offline check passed.
- Run 14 only found the cause (it logged every caller); run 15 confirmed the fix and the timer.
- Run 16: the menu passed runs 13-15 with the new controls but not the approved mock's look, and was called built. The user noticed. No check compared the page with the mock. Change: memory note compare-built-page-with-mock (render the page with build.py --menu and set it beside the mock before the game run). Run 16 passed 26/26.
- Changes: Tools/offline/rolllooks.lua "the first try it, window just made" runs OnHide on Hide as the game does; engine rule forever.frames.hide-new-frame-runs-onhide (Tools/engine/rules/ui-frames.lua).

Runs 11 and 12: run 11's stand-in popup was drawn from the XML alone and missed the edge tint and the bar's width that GroupLootFrame.lua and the XML set. Caught by the user's question, not the test. Lesson made a change: a stand-in of a game frame is built from its XML and its setup code, both read in full (Dev/RollLookTest.lua StandIn).

Runs 19 and 20: the page was rearranged (preview on top, one card) and three Style checks still counted two preview cards and a Vision check needed a scroll. Run 19 caught them, plus a real overlap (the preview's status line over Move). Change: Dev/RollLookTest.lua counts the one card; the status line stays hidden (Visions/RollWindow.lua). Run 20 passed.
