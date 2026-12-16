# Post-mortem: Feature: TRP3 full title + guild
Date: 2026-12-16. Runs: 4 (budget 3), 2 wasted. Ledger: Tools/tests/trp3-support.md

## Runs (from the queue's history)
  run 1 q8cf0 trp3support solo ready lines back | why first | answers: Does TRP3's own title/guild text show beside our name in CineMode with the ticks off? With both ticked: does our line say both and TRP3's two hide? | forever DONE pass=3 fail=0 skip=0  WASTED (test-bug)
  run 2 q456d trp3support solo ready lines back | why test-bug | answers: With TRP3 drawing its own Full title and guild, do they show beside our name today, and are they hidden with both ticks on? | forever DONE pass=3 fail=1 skip=0  WASTED (test-bug)
  run 3 q8f50 trp3support solo ready lines back | why test-bug | answers: With TRP3's subtext on and name-only mode on, do its own lines show beside our name today, and are they hidden with both ticks on? | forever DONE pass=3 fail=0 skip=0
  run 4 qdd87 trp3support solo ready lines back | why new-question | answers: Which gate of TRP3's UpdateNamePlateSubText stops its own title/guild lines on the stand-in's plate; do they show beside ours when it passes? | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Run 1 (q8cf0): the step never made TRP3 draw its own lines, so "its lines hidden" passed with nothing to hide; the answer to "do they show beside ours" was empty.
- Run 2 (q456d): assumed this player's TRP3 had its subtext on; it was on "Nothing", and a verdict required TRP3 to draw (FAIL on a wrong expectation).
- Run 3 (q8f50): set the subtext on, but not seen that TRP3 also needs its friendly-player name-only mode; its lines still never drew.
- Run 4 (qdd87): the gates log found it: name-only reads false (cause of that not known).

## What would have caught it before the run
Reading TRP3's UpdateNamePlateSubText (NamePlatesBlizzard.lua:451-514) before run 1: its gates are the subtext mode, the name-only mode (a CVar cache), ShouldShowName and a kept display info. A gates log in run 1 would have named the failing one at once.

## Changes made because of it
Dev/TotalRP3SupportTest.lua, the lines step: it now reads and logs every gate of the other addon's draw before asking whether its text shows (the "TRP3's gates" log), turns its subtext on for the run and puts it back (also in putBack), and logs rather than fails when the other addon doesn't draw. Still needed: a way to set TRP3's name-only mode that sticks (its CVar cache), so the double-up case can be seen.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
