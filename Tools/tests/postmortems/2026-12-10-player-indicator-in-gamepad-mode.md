# Post-mortem: Player indicator in gamepad mode
Date: 2026-12-10. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/gamepad-compass.md

## Runs (from the queue's history)
  run 1 q8324 softtarget compass | why first | answers: is the gamepad ring the compass, which CVar shows/hides it, what the filters change, is it Self Highlight, does the notch follow facing | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 2 q71b7 softtarget ring | why test-bug | answers: which setting draws the ring (target circle, Self Highlight, compass), what makes it show (target on you, soft target), who holds it | forever DONE pass=1 fail=0 skip=0
  run 3 q0bbe softtarget arrow | why new-question | answers: does the Self Highlight ring have the arrow the user saw, with the gamepad UI on / off | forever DONE pass=1 fail=0 skip=0
  run 4 qb466 softtargetkbm arrow | why new-question | answers: does the Self Highlight ring have the arrow the user saw, with the gamepad UI on / off | forever DONE pass=1 fail=0 skip=0

(Also run q377c, softtargetkbm ring, gamepad UI off: missing from this list, since the conversation was rewound
after it was queued; PASS, it showed the ring.)

## What went wrong
- q8324 (wasted): it flipped settings and took shots without first having the ring on screen, so no shot
  could show which setting draws it. Nothing told the player to stand still, so they moved through the shots,
  and the "turn a quarter turn" check ended in 0.8 s on that movement. Self Highlight's circle needs two
  CVars on together; the step set each one alone.
- q0bbe / qb466 were needed: the arrow was a new question from the user after the ring was found. The earlier
  ring shots had the character facing away, which hides the arrow behind its legs.
- q0bbe's own log copy wasn't saved apart (the next test in the queue started before a reload); it was read
  from softTargetTestLog instead.

- q57a6 (run 6, avoidable): "face away from your target, side-on to the camera" was hard to do with the
  camera behind you; the shot had the target ahead, same side as facing.
- qb7dd (run 7, wasted): no target at the click; the step asked for target + turn + camera in one go and
  checked the target only after the answer.
- Runs 6 and 7 could have been skipped: whether a target turns the arrow can't change "can we control it?",
  since an addon can neither turn you nor pick your target. Checking what the answer would change, before
  queueing, would have ended it after run 5.

## What would have caught it before the run
- Reading Blizzard's CombatOverrides.lua first: it shows the Self Highlight dropdown writes Circle and Anywhere
  together, so a two-CVar shot belonged in run 1.
- A rule for any "what is this on screen" probe: get the thing on screen first (ask the player to show it),
  then change settings hands off.
- Shots of something on the ground: take them side-on as well as from behind.

## Changes made because of it
- Dev/TestKit.lua:1441: every screenshot line now says "you were MOVING, N yd/s, box <mode>" when the
  player moved as it was taken, so a shot of a moving scene is flagged in the log, not found by eye.
- Dev/TestKit.lua:370: Kit.ConsoleWords takes a cap, so a step can list a whole CVar family (gamepad: 90).
- Dev/SoftTargetTest.lua: step `ring` asks the player to show the thing first, then says hands off over the
  shots; Together() sets CVars that work as a pair in one go (Self Highlight Circle + Anywhere).
- Tools/engine/rules/nameplates-units.lua: rule forever.self-highlight.circle-is-gamepad-ring (the ring, its
  two CVars, the arrow, both modes), so the next session starts from it.
- Dev/SoftTargetTest.lua ArrowTarget: the target is asked for on its own with a WaitFor check (target exists,
  not you) before the main ask, so a missing setup can't reach the answer buttons.
- Not made: a queue check that asks "what would each answer change?" (it'd be a --answers companion,
  e.g. --decides); the plan-tree section in the ledger is where that lives today.
- Not made: saving q0bbe's log copy apart when the next queued test starts with no reload in between. It needs
  a look at Dev/TestQueue.lua's per-id copy.

## Cause
cause: test-bug
