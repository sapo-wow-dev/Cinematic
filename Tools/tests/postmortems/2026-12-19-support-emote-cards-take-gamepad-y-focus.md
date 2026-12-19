# Post-mortem: Support: Emote cards take gamepad Y focus
Date: 2026-12-19. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/gamepad-buffs-card.md

## Runs (from the queue's history)
  run 1 q99b2 emotepadbuffs  | why first | answers: Q1 does the buff view open and move with a card up; Q2 do cards take its focus or buttons; Q3 if so, also with Emote Vision off | forever DONE pass=5 fail=2 skip=0
  run 2 q242d emotepadbuffs  | why next-build | answers: Q4 do the three controller views show the frame and fade it after B | forever DONE pass=6 fail=0 skip=0
  run 3 qa0e7 emotepadbuffs grabopen grabview window dpad | why new-question | answers: Q5 does the grab take Y from the game; Q6 bags with a card up; Q7 D-pad grab vs LB+RB+D-pad | forever DONE pass=3 fail=2 skip=1
  run 4 qba53 emotepadbuffs grabopen grabview window dpad | why next-build | answers: Q8 after the fix: LB+RB+Y and LB+RB+D-pad with a card up, the card holds nothing in a view and in bags | forever DONE pass=5 fail=0 skip=1

## What went wrong
- Run 1 never pressed the card's grab button, so the bug was missed and the player nearly told we couldn't
  find it; the user caught it.
- Test wording lost two steps: run 3 asked about a card already gone, run 4 asked for a press that rightly does
  nothing without saying so.

## What would have caught it before the run
- Reading nameLink.pad in Visions/EmoteVision.lua: the face buttons are bound only after the grab button.

## Changes made because of it
- .claude/skills/test/SKILL.md, "Widen the net": press our bindings' second stage, then the game's chords.
- Tools/engine/rules/ui-frames.lua forever.gamepad.override-takes-chord.
- Dev/PadBuffsCardTest.lua grabview: says nothing should happen; no question with no card up.
- Tools/offline/emotepadyield.lua: the yielding, offline.

## Cause
cause: missed-state
