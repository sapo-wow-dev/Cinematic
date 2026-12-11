# Post-mortem: Feature: TRP3 support
Date: 2026-12-10. Runs: 5 (budget 3), 4 wasted. Ledger: Tools/tests/trp3-support.md

## Runs (from the queue's history)
  run 1 qfcfe addonkit totalRP3 | why first | answers: do the trp3Toolbar and trp3TargetBar rows hide, stay hidden and come back; is every TRP3 frame on screen covered; does the ready recipe get its toolbar and target bar up | forever DONE pass=12 fail=0 skip=20
  run 2 q3dce trp3support solo ready api showin back | why new-question | answers: do TRP3's real register calls answer through ns.IsTRP3Player (and at what cost); are friendly player plates held for the row only while ticked; does the row bring a roleplayer's name up and no other | forever CUT-OFF  WASTED (cut-off)
  run 3 q7a70 trp3support solo ready barhide back | why new-question | answers: Is the TRP3 target bar really hidden by its row, and if a box stays in the shot, which frame draws it? | forever STOPPED pass=1 fail=1 skip=0  WASTED (stopped)
  run 4 q6a85 trp3support solo ready barhide back | why test-bug | answers: With its row on, is the TRP3 target bar really hidden when the row hides, and if a box stays in the shot, which frame draws it? | forever CUT-OFF  WASTED (cut-off)
  run 5 q291c trp3support solo ready barhide back | why test-bug | answers: With its row on and hidden by its real key, is the TRP3 target bar gone from the screen, and if a box stays, which frame draws it? | forever CUT-OFF  WASTED (cut-off)

## What went wrong
- Runs 2, 4, 5 (q3dce, q6a85, q291c): not wasted. Every step ran; the queue
  said CUT-OFF because the last step ("back", your addons back after solo)
  reloads, which the queue read as a /reload mid-test. q3dce all PASS, q291c
  all PASS.
- Run 3 (q7a70): test bug. The new barhide step didn't turn the row on (a new
  addon's rows start off) and compared frame rects that are secret on
  Forever: a Lua error.
- Run 4 (q6a85): test bug. It hid the row by the bare key "trp3TargetBar";
  an addon row's force key is its group, "addon:trp3TargetBar", so nothing
  was hidden.
- Also: the user mistook "Can't do it" for Reload: after the solo Reload, the
  setup box put Can't do it in the same big spot.

## What would have caught it before the run
- The row-off and wrong-key bugs: an offline run of the step's logic on the
  stand-in (Tools/offline/trp3support.lua checks 20-22 now do it, and failed
  on both: "not managed", then "aimed at 1") before queuing.
- The secret rects: known.py / the Forever secrets notes (GetScaledRect on
  game frames); not looked up before writing EnumerateFrames code.
- CUT-OFF: nothing before the run; the queue itself needed to know.

## Changes made because of it
- Dev/TestKit.lua Run:SaveResume: a Reload with no steps left saves
  CinematicDB.testKitEndedAtReload (its tallies); the kit's login line says
  "ended at its last step's Reload", not "cut off".
- Dev/TestQueue.lua (login, before the CUT-OFF record): that note makes the
  run DONE with its tallies. Pinned by Tools/offline/testqueue.lua "last
  step's Reload: DONE, not CUT-OFF".
- Dev/TestKit.lua Run:Buttons + Kit.GIVE_UP: "Can't do it" goes in the small
  row, never the big spot under the box. Pinned by Tools/offline/testkit.lua
  "Can't do it: small, up top".
- Tools/offline/trp3support.lua 20-22: the TRP3 rows managed under their own
  groups and aimed at 0 by the right force key.

## Cause
cause: test-bug
