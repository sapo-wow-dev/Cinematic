# Post-mortem: Addon support Polestar
Date: 2026-12-16. Runs: 12 (budget 3), 4 wasted. Ledger: Tools/tests/addon-polestar.md

## Runs (from the queue's history)
  run 1 q1960 addonkit Polestar | why first | answers: Does every Polestar row hide, stay hidden and come back with the guide window, arrow and buttons? Which of its unnamed trackers draw on screen and are NOT COVERED? Does its own opacity/idle fade undo ours? Any dev error or taint? | forever DONE pass=10 fail=1 skip=20  WASTED (setup)
  run 2 q78ca addonkit Polestar | why setup | answers: Is the Polestar launcher made and does its row hide, stay hidden and come back? Is every frame on screen covered now (the XP-bar mark)? Still 0 dev errors? | forever DONE pass=11 fail=0 skip=20  WASTED (test-bug)
  run 3 q219b addonkit Polestar | why test-bug | answers: does the player's health or power differ between the baseline and Polestar stages; do the 3 PlayerFrame alpha FAILs repeat | forever DONE pass=11 fail=0 skip=20
  run 4 qe7e8 addonkit Questie | why new-question | answers: does Questie's kit run show the same PlayerFrame alpha secret then / 1 now FAILs as Polestar's three runs | forever DONE pass=14 fail=1 skip=20  WASTED (setup)
  run 5 qe067 addonkit Questie | why setup | answers: do Questie's tracker rows hide, stay hidden and come back with a quest in the log; does its PlayerFrame alpha swing repeat | forever DONE pass=14 fail=0 skip=20
  run 6 q1ef2 addonkit Polestar | why new-question | answers: does Polestar's kit run pass with 0 FAIL now that Questie's clean run showed the PlayerFrame swing comes and goes | forever DONE pass=10 fail=1 skip=20
  run 7 qe227 addonkit Polestar | why missed-state | answers: is every Polestar frame on screen covered now, the +1 level overlay on the XP bar included | forever DONE pass=12 fail=0 skip=20
  run 8 q3f73 polestar  | why new-question | answers: Q3: Polestar opacity/idle fade/alpha repaint vs our guide fade; arrow with guide hidden; buttons by row | forever DONE pass=0 fail=1 skip=2  WASTED (test-bug)
  run 9 qd38d polestar  | why test-bug | answers: Q3: Polestar opacity/idle fade/alpha repaint vs our guide fade; arrow with guide hidden; buttons by row | forever DONE pass=13 fail=1 skip=0
  run 10 q3322 polestar  | why new-question | answers: Q5: does PolestarTargetAnchor reach 0 by its row, and when | forever DONE pass=14 fail=0 skip=0
  run 11 q1594 polestar  | why new-question | answers: Q4d: who sets PlayerFrame alpha without and with Polestar; secret or 1 in each state in one run | forever DONE pass=14 fail=0 skip=0
  run 12 qdebd polestar  | why new-question | answers: Q4e: our entry's curveDrawn/manaSecret for PlayerFrame without and with Polestar | forever DONE pass=14 fail=0 skip=0

## What went wrong
- Run 8 q3f73: I queued the own test with no solo step, so Polestar wasn't loaded ("Polestar isn't loaded"); the other addon own tests (FlareUI, Guidelime) define solo/back/done steps and mine copied none. Nothing checked the addon list before queueing.
- Run 4 qe7e8 (Questie comparison, earlier session): its quest log was empty, so its rows never ran (setup).
- Run 9 qd38d: not wasted, but its one FAIL (target anchor 0.55) was the test judging a delayed fade at 2.5 s; run 10 sampled it over time (0 at 5 s). A fade with a delay was not known; judging at one instant was the test's fault.
- Runs 3-7: the PlayerFrame swing was repeated four times through the kit with a state line that couldn't show the cause; only runs 11-12 (a probe inside one run, both states) learned something.

## What would have caught it before the run
- Run 8: a preflight that an addon's own test has a solo step (or that its addon is on the list) before queueing; reading Dev/FlareUISupportTest.lua's steps first.
- Swing: a probe inside one run in BOTH states (what runs 11-12 did) instead of repeating the kit's two-stage diff.

## Changes made because of it
- Dev/PolestarSupportTest.lua: the test now has solo, back and done steps (solo before setup, back/done last) and the swing0/swing1 probe steps; the buttons step samples over time and judges at 5 s.
- No change to the shared kit/queue made (this task named only Polestar files): what would have caught run 8 is testqueue.py add refusing an addon own test (a ns.TestKit.DefineAddonReady addon's test) with no "solo" step; or DefineAddonReady adding solo/back/done steps itself. Needs the user's OK (queue + TestKit are shared).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug

## Addendum (runs 13-14)
- Run 13 q864b (login probe) named who sets the swing (our own ease, PersonalResources.lua:727): runs 3-7 repeated the two-stage kit diff without being able to show it; a probe in the login path was the discriminator. Run 14 qa43b: the kit run with the swing declared, 0 FAIL.
