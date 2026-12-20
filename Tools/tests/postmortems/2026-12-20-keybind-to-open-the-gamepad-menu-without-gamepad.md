# Post-mortem: Keybind to open the gamepad menu without gamepad mode
Date: 2026-12-20. Runs: 6 (budget 3), 1 wasted. Ledger: Tools/tests/gamepad-menu-key.md

## Runs (from the queue's history)
  run 1 q9221 radialprobe  | why first | answers: Q3-Q10: forced show, mouse aim, its own picks, taint after, combat, rebuild from its parts, secure clicks for the other entries | forever DONE pass=11 fail=2 skip=1
  run 2 q0aa2 wheelpad  | why next-build | answers: Q11 look, pages and aim; Q12 a slot's /click; Q13 page turn and Social in a fight | forever STOPPED pass=0 fail=1 skip=0  WASTED (stopped)
  run 3 qd632 wheelpad  | why test-bug | answers: Q11 look, pages and aim; Q12 a slot's /click; Q13 page turn and Social in a fight | forever DONE pass=6 fail=1 skip=0
  run 4 q4a41 wheelpad  | why missed-state | answers: Q13 Social picked while in a fight; Q11's header place on screen | forever DONE pass=2 fail=0 skip=0

  run 5 qe3c7 wheelpad  | why user-redo | answers: Q14 spots against the game's wheel, Q15 Chat, Q16 PvP art, Q17 highlight | forever DONE pass=8 fail=0 skip=1 (Chat: the user's issue; 3 errors from hiding the game's wheel)
  run 6 qa371 wheelpad  | why test-bug | answers: Q15 Chat opens with a /run line | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Run 2 (q0aa2, wasted): Quality of Life was off in the saved settings, so the Menu wheel wasn't loaded.
- Run 3 (qd632): the one mob died before Social was up, so the fight check proved nothing; the header over the
  top names showed only in the shots.

- Runs 5 and 6: the user compared our wheel to the game's and found icons about a fifth too close in; I had matched
  the art by eye. A bare /s macro opens no chat box; checked only in game.

## What would have caught it before the run
- Run 2: reading loadQoL and wheelMenuOn in the saved settings before queuing (preflight on disk).
- Run 3: a fight check that only ends once the pick is made with the fight still on. The header: laying its
  offsets out against the game's XML anchors instead of judging them by eye.

- Runs 5-6: measuring ours against the game's anchors first (the compare step now does, 0.0000 off), and a chat
  pick tried through the player's own path before the wide run.

## Changes made because of it
- Dev/MenuWheelPadTest.lua:55: a load step turns Quality of Life and the wheel on (one Reload).
- Dev/MenuWheelPadTest.lua:135: the fight step passes only with the window up during the fight, and asks again.
- QoL/MenuWheel.lua:78: header and dot heights taken from the game's anchors.
- QoL/MenuWheel.lua PAD_SEG/PadIconAt: icon spots from the game's XML and its scaled pull; Dev/MenuWheelPadTest.lua
  compare step measures both wheels over the art's width (0.008 allowed).
- Tools/errors/known.lua radial-hide-interact-target-forbidden: never hide the forced game wheel from our code.
- Not done: a queue check for this (Tools/testqueue.py refusing a test whose `files` belong to a part the saved
  settings leave out). It would need testqueue.py to map files to parts and read loadQoL and the other load keys.

## Cause
cause: test-bug
