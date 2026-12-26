# Post-mortem: Design feedback on new style
Date: 2026-12-26. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/card-vision-page.md

## Runs (from the queue's history)
  run 1 qa26d cardpage  | why first | answers: Q3 every view and card in real letters, nothing over or cut; Q4 a look tried, picked, given to all, reset; Q5 Revived in the top bar; Q6 cost in ms; Q7 a real drag | forever DONE pass=24 fail=1 skip=0; retail DONE pass=25 fail=0 skip=0
  run 2 q8b2f cardpage views revived drag | why next-build | answers: Q5 top bar words readable in the picture; Q7 where a real drag lands on Forever | forever DONE pass=7 fail=1 skip=0
  run 3 q7071 cardpage views revived | why next-build | answers: Q5 top bar words in the bar and readable on retail with the letterbox off | retail DONE pass=6 fail=0 skip=0
  run 4 qe19e cardpage drag | why missed-state | answers: Q7 where a real drag lands on Forever | forever DONE pass=1 fail=1 skip=0

## What went wrong
- Run 1: the drag's fail couldn't be read, the log didn't say where the words were let go. Top bar words 3 px tall in the picture passed as "inside the picture"; only the shots showed it.
- Run 2: nobody at the mouse, a 60 s timeout read as a fail.
- Run 4: the drag worked; the test wanted the lower third whatever box it ended on.

## What would have caught it before the run
- The words' height in the picture, letterbox on and off: offline, before run 1.
- Comparing the card's place with the box it was let go over, from the start: runs 2 and 4 not needed for the drag.

## Changes made because of it
- Dev/CardVisionPageTest.lua:222: the drag logs where it was let go, is compared with that box, and is a skip when nobody drags.
- Dev/CardVisionPageTest.lua:186 and Tools/offline/cardpage.lua:282: a top bar card must be in the bar and at least 11 tall, letterbox on and off.
- Visions/CardsPage.lua, NearestSpot: the lower third's drop area is its box's.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
