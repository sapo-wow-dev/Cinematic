# Post-mortem: Quick cams gamepad and frame options
Date: 2026-12-20. Runs: 6 (budget 3), 2 wasted. Ledger: Tools/tests/quick-cams.md

## Runs (from the queue's history)
  run 1 q7058 quickcamspad  | why first | answers: Q6 macro click from the pad bar, Q7 bar editor takes it, Q8 macro icon, Q9 stick aim | forever DONE pass=6 fail=0 skip=2
  run 2 qc9d6 quickcams page row | why next-build | answers: Q10 hidden row mouse and click, four tabs draw right | forever DONE pass=9 fail=0 skip=0
  run 3 qf578 quickcamspad  | why next-build | answers: Q11 closed by let go, Q12 stick events and camera held, Q13 wheel art, Q14 right stick click cancels | forever DONE pass=5 fail=2 skip=0  WASTED (test-bug)
  run 4 q4ac2 quickcamspad  | why test-bug | answers: Q11 let go plays the move, Q13 wheel art, Q14 stick click cancels | forever DONE pass=8 fail=0 skip=0

## What went wrong
- q7058: the test looked for bar macros in slots 1..180 only; the controller bar's are elsewhere.
- qf578 (wasted): the test fed the wheel a pick by hand and left the pad's events on, so a resting reading played it and the real push then toggled it off. It also took a move still on its way back as "something played".

- q490a (run 5, wasted in part): the new key step wanted F9, already the player's wheel key, so it skipped and the next step failed; the shot backing went behind a full-screen frame and blacked the picture. One wheel failure there has no known cause and didn't come back in qd440 (run 6).
- Fix: the key steps are gone (Q5 answered), the backing goes behind the wheel's face, and a hide is logged with its path (Dev/QuickCamsTest.lua, step wheel).

## What would have caught it before the run
- Reading Blizzard's ActionBindingUtil.lua for bar slots, and InputAxisBinding.lua (it waits for a centred stick) for the resting readings. Both were in the export.
- The offline stand-in sends only the events the test writes, so it couldn't show either.

## Changes made because of it
- Engine rule forever.gamepad.bar-slots-apart (Tools/engine/rules/ui-frames.lua:1921).
- Engine rule forever.gamepad.frame-takes-stick, with the hand-fed pick as a way that fails (Tools/engine/rules/ui-frames.lua:1935).
- The test takes the pad's script off for a hand-fed pick, and stops any move before it judges "nothing played" (Dev/QuickCamsTest.lua:272, :304).

## Cause
cause: test-bug
