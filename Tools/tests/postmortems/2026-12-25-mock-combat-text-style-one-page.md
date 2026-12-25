# Post-mortem: Mock: Combat Text Style, one page
Date: 2026-12-25. Runs: 4 (budget 3), 2 wasted. Ledger: Tools/tests/combattextstylepage.md

## Runs (from the queue's history)
  run 1 q0963 combattextstylepage  | why first | answers: Q1 views fit in real letters; Q2 numbers over the plates and above the background; Q3 which mob display is a gnoll; Q4 every control works and undoes; Q5 Text on You fits its low stage; Q6 cost | forever DONE pass=42 fail=4 skip=0; retail DONE pass=19 fail=3 skip=1  WASTED (test-bug)
  run 2 qacde combattextstylepage views stage models | why test-bug | answers: Do the figures' heads show with the camera on the face, else which of five camera steps; is a readable number ever past the top; does the page off keep its numbers on retail; does Experimental cover anything | forever DONE pass=13 fail=0 skip=0; retail DONE pass=11 fail=0 skip=0  WASTED (test-bug)
  run 3 q1ea3 combattextstylepage models | why test-bug | answers: Do both figures' heads and shoulders show whole under their plates; can the numbers in one view be read | forever DONE pass=3 fail=0 skip=0; retail DONE pass=3 fail=0 skip=0
  run 4 qa7c3 combattextstylepage views you controls | why next-build | answers: Do the longer pages fit in real letters; does the first page have only the kinds the game makes; is no text on another; does every control undo | forever DONE pass=26 fail=0 skip=0; retail DONE pass=6 fail=0 skip=1

## What went wrong
- Run 1: the figures sat too low and numbers were cut at the stage's top; seen in the shots, no check looked.
- Run 2: five camera steps tried and none kept; the whole figure without a camera was the answer. Hits in one view too close together.
- Run 4 was a new build (the user's simpler pages). Its shots showed Combat Text's numbers on each other, there since run 1 and reported by no check.

## What would have caught it before the run
- Overlap and the cut at the top: offline, from each number's place, width and size. The figures' height needs the game (a model's empty air isn't in our data).

## Changes made because of it
- Tools/offline/combattextpage.lua:520: `apart ct`, every kind of Combat Text view played for 12 s, no number on another (16.6 px found, 2.5 now).
- Tools/offline/combattextpage.lua:406: the same for Text on You, in each quick look.
- Dev/CombatTextStylePageTest.lua, step you: the same with the game's real letters; step stage: a number past the top.

## Cause
cause: test-bug
