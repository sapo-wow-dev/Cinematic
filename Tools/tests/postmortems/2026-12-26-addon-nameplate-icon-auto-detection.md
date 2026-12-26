# Post-mortem: Addon nameplate icon auto-detection
Date: 2026-12-26. Runs: 3 (budget 3), 1 wasted. Ledger: Tools/tests/bbp-quest-marks.md

## Runs (from the queue's history)
  run 1 qf554 bbpsupport  | why first | answers: with only an NPC's name up, is each BBP mark on our spot beside the name and stays there when BBP redraws it; with the switch off is it the player's picture; with CineMode off is it on BBP's own spot at full; is none left held on a plate that's gone | forever DONE pass=11 fail=1 skip=0
  run 2 q36c7 bbpsupport solo name update before list | why next-build | answers: with only an NPC's title or name up, is each BBP mark right beside that text, also after BBP redraws it and after the switch goes off and on | forever DONE pass=5 fail=3 skip=0  WASTED (test-bug)
  run 3 qd0b0 bbpsupport solo name update before list | why test-bug | answers: with only an NPC's title or name up, is each BBP mark right beside that text, also after BBP redraws it and after the switch goes off and on | forever DONE pass=8 fail=0 skip=0

## What went wrong
Run 1: the mark went by the name, see-through while a title shows alone, and the test read that same name, so it passed; only the shot showed it. Run 2: the player was running, no NPC text in view, and the log didn't say why it looked at nothing.

## What would have caught it before the run
Run 1: an offline cell with a title alone. Run 2: a wait for standing still with NPC texts up, before each look.

## Changes made because of it
Tools/offline/platequestmarks.lua: a title alone, name and title, an icon in front. Dev/BetterBlizzPlatesSupportTest.lua:85 judges by the text that shows (Seen), :95 waits for standing still by NPC texts (stillByNames), :144 logs what each look left out.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
