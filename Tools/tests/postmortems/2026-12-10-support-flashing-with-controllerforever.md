# Post-mortem: Support: flashing with ControllerForever
Date: 2026-12-10. Runs: 4 (budget 3), 3 wasted. Ledger: Tools/tests/cf-flicker.md

## Runs (from the queue's history)
  run 1 qed8e cfflicker  | why first | answers: Does any frame (ours, the game's HUD, UIParent, ControllerForever's) flicker with ControllerForever alone beside Cinematic and the player's 13 settings, gamepad UI on: CineMode off, on, and on a short walk? Which frame, and is it ours? | forever CUT-OFF  WASTED (cut-off)
  run 2 q30f2 cfflicker  | why setup | answers: With exactly the player's ControllerForever parts (not all 14), does any frame flicker with CineMode off, on, or on a short walk? | forever CUT-OFF  WASTED (cut-off)
  run 3 q5f6b cfflicker  | why missed-state | answers: Player confirmed it's only with ControllerForever on. With a profile like theirs (fresh defaults + 13 changes, QoL out) and their 5 parts, does any frame flicker with CineMode off, on, or on a walk? | forever CUT-OFF  WASTED (cut-off)
  run 4 q3200 cfflicker  | why test-bug | answers: With a profile like theirs (fresh defaults + 13 changes, QoL out) and their 5 parts, does any frame flicker with CineMode off, on, or on a walk? | forever DONE pass=7 fail=1 skip=0

## What went wrong
- qed8e, q30f2: every step ran and the data is good, but the test's last step reloaded (solo off) before
  the queue saved, so both were marked cut-off/wasted. Not reproduced in either.
- q30f2 was needed only because qed8e's solo kept all 14 ControllerForever parts, not the player's 5.
- q5f6b: another session's totalRP3 solo was on; solo refused silently, ControllerForever never loaded,
  steps 2-5 skipped, and the back step's solo off ended that other test's solo.
- q3200: clean, not reproduced. All four runs watched the wrong thing: the user's ControllerForever has
  every skin off (empty `skins` table) and nothing in its game-windows-Off list, so ControllerForever
  faded nothing in any run. Its Chat Skin / Frames Skin / windows Off (the parts that set alpha on frames
  Cinematic fades) are all off by default.

## What would have caught it before the run
- Reading the other addon's code for what it does to the frames we fade (SetAlpha on game frames, its
  fade settings and their defaults) before run 1, and checking the user's saved settings for them. Two
  greps found the Chat Skin and windows Off in minutes, after four runs.
- The queue's other-solo state: one look at CinematicDB.soloAddons before queueing.
- The cut-off marking: the Forever Immersion test's back step had the same reload.

## Changes made because of it
- Dev/AddonTest.lua:215 ns.SoloAddons takes a parts list (only those parts kept), partsOff recorded at
  :355, and SoloCheck doesn't call them split; Tools/offline/addontestsmarts.lua checks it.
- Dev/ControllerForeverFlickerTest.lua:193 fails if another test's solo is on; :297 back only ends its own
  solo; :300 no reload of its own, the queue's Reload saves.
- Dev/ControllerForeverFlickerTest.lua:247 a fresh profile like the player's (defaults + their changes).
- Run 5 sets the other addon's own fade settings (its Chat Skin) instead of watching with them off.
- Not made: a general /support or addon-support check "read the other addon's fade settings and the
  user's saved values first" - needs the user's OK to change the skill.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
