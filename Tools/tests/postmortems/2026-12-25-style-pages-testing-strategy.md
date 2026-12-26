# Post-mortem: Style pages testing strategy
Date: 2026-12-25. Runs: 5 (budget 3), 0 wasted. Ledger: Tools/tests/stylewalk.md

## Runs (from the queue's history)
  run 1 q5181 stylewalk  | why first | answers: Q1: does each control move the page's picture in the game? Q2: do the game's own frames follow and go back with Undo? Q3: does each view look right with all of it changed (shots)? | forever DONE pass=32 fail=2 skip=0; retail DONE pass=27 fail=8 skip=1
  run 2 q3924 stylewalk unit plate name personal | why next-build | answers: Do nameplate cast colors show and go back? Do the unit bar numbers keep their shadow after Undo? Do the real plates go back, now each is told apart by its frame? Does the width box say 200 px? | forever DONE pass=10 fail=6 skip=0
  run 3 qd035 stylewalk unit plate | why next-build | answers: Do unit names and bar numbers get their own font and shadow back? Do health bars get their own color back after a kind's color and Fades to? Does everything go back after each view? Does Forever read a plate bar's color back as white? | forever DONE pass=4 fail=7 skip=0
  run 4 q77c0 stylewalk unit | why next-build | answers: Which way gives a text its own font back on Forever? Do your name and health number get theirs back after Undo? | forever DONE pass=2 fail=3 skip=0
  run 5 q15a6 stylewalk unit | why next-build | answers: Do the bar numbers get their own font and size back after Undo, now ours is a font object? Does the shipped pair give 4 fonts back on spare texts? | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Runs 2 and 3 were spent on two guesses at how a text gets its font back; run 4 measured every way at once and settled it.
- Run 2's verdicts missed the white health bars (read 0.06 s after a pick, while colors ease in); only its shots showed them.
- Some fails were the test's: plates told apart by list order, a bar that came up mid-check, a color not heard yet.

- The test changed the player's own Edit Mode layout (minimap 100% > 50% > 200%, retail) and didn't put it back: its put-back knew only our settings.

## What would have caught it before the run
- The side-by-side probe in run 1's unit step, as soon as one text's font stayed ours: runs 2 and 3 not needed.
- A stand-in text on which SetFont sticks, as the game's does: the offline one gave every font back.

## Changes made because of it
- Tools/offline/fontback.lua: a text that behaves as the game's; every Style file that puts a font on one, on and off. The old way fails 15 checks.
- Tools/engine/rules/ui-frames.lua, all.fontstring.same-font-object-after-setfont: the measured rule.
- Dev/StyleWalkTest.lua:129 (each bar's color heard as given), :516 (our font and its own back on spare texts), and every view's put-back held against the page's start.

- Dev/StyleWalkTest.lua GameNow/GameBack/GameLeft: the game's own settings kept, put back, a FAIL if left; Tools/offline/stylewalkkit.lua step 7 pins it.

## Cause

cause: game-fact
