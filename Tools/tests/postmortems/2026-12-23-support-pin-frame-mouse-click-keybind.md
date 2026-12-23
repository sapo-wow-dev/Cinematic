# Post-mortem: Support: Pin Frame mouse-click keybind
Date: 2026-12-23. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/pinframe.md

## Runs (from the queue's history)
  run 1 qef49 pinframe ctrlclick | why first | answers: Does the engine take CTRL-BUTTON1 set from Lua and fire the pin key on a real Ctrl+Left click, and does the click also ping the minimap? | forever STOPPED pass=3 fail=1 skip=0  WASTED (stopped)
  run 2 q795b pinframe ctrlclick | why test-bug | answers: Does a real Ctrl+Left click fire the pin key bound to CTRL-BUTTON1, and does it also run the minimap's click? | forever DONE pass=4 fail=1 skip=0
  run 3 qa343 pinframe ctrlclick | why missed-state | answers: Did the CTRL-BUTTON1 override run Cinematic_PinFrame at all, and what was under the mouse at the click? | forever DONE pass=4 fail=1 skip=0
  run 4 qc84a pinframe midclick button4 button5 | why new-question | answers: Do BUTTON3, BUTTON4, BUTTON5 bound to the pin key run it with the mouse over the minimap? | forever DONE pass=3 fail=3 skip=0
  run 5 q707b pinframe clickpin | why next-build | answers: Does the Pin row show the click, and does one real Ctrl+Left click on the minimap keep it up (the built listener, not a binding)? | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Run 1 (qef49): the probe registered MINIMAP_PING on a frame; Forever refuses it ("unknown event"), the step stopped before the real click.
- Runs 2 and 3: the click was made but the log could not say whether the binding never ran or the click missed (no counter on Cinematic_PinFrame, no focus logged): run 3 added both. Run 2 should have logged them.
- Run 4 asked for the three other buttons: needed (the user asked), not wasted.

## What would have caught it before the run
known.py on the event name before writing the probe (it names forever.minimap.ping-event-closed); and counters on the action the binding runs plus the frame under the mouse in the first click run.

## Changes made because of it
- .claude/skills/test/SKILL.md line 56-59: every event name a new probe registers goes through known.py.
- Tools/engine/rules/ui-frames.lua (last rule, forever.binding.mouse-button-over-frame): a mouse-button binding never runs over a frame, GLOBAL_MOUSE_DOWN does; so the next question about a click key finds it at once.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
