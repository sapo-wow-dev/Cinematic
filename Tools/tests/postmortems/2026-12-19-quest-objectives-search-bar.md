# Post-mortem: Quest objectives search bar
Date: 2026-12-19. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/quest-tracker-search.md

## Runs (from the queue's history)
  run 1 q1690 questfocus search box | why test-bug | answers: Q2 faded magnifier takes no clicks; Q3 header stays and quests filter under it; Q4 a real click, typing and Escape; Q6 every tracker area filters; Q7 do the others fade fully while you type by hand | forever DONE pass=8 fail=3 skip=0; retail DONE pass=7 fail=5 skip=0
  run 2 q0d3b questfocus search box | why next-build | answers: Q11 each result's icon matches the game's own | forever DONE pass=15 fail=0 skip=0
  run 3 q2caf questfocus search box | why next-build | answers: Q14 each result's lines match the game's own block | forever DONE pass=20 fail=0 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- q1690: the game's quests stayed faint. The search stepped the fade 0.25 s and then idled, so filtering the
  game's own tracker could never look right. One by-hand FAIL was also the test's own (a shot inside a wait).
- q0d3b and q2caf were the player asking for more of the tracker's look (icon, then level, color, tags, lines) one
  piece at a time, after seeing our plain list beside the tracker. Not failed runs, but avoidable rounds.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- Reading the game's quest tracker module (title, icon, line code) when the own list was first built, and
  listing every part a row shows, so the whole look went into one build.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Dev/QuestFocusTest.lua:533: every listed row is compared with the game's own block (icon, level, title, lines),
  so a part the list doesn't copy fails the run instead of waiting for the player to see it.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state

## Later: blocked lines with the gamepad UI on (found by the user, not by a run)
- What went wrong: every run had the gamepad UI off, so a row click was never tried with it on; it was blocked and kept raising errors. Also the title's font (bigger than the tracker's) and the missing hover light passed every run and were seen by eye.
- Would have caught it: a gamepad step for any click of ours that opens a game window or panel.
- Changes made: /cine debug questpad (Dev/QuestFocusTest.lua), known error quest-details-gamepad-open, engine rule forever.gamepad.quest-details-secure-click, the title-size and hover verdicts in the box step.
