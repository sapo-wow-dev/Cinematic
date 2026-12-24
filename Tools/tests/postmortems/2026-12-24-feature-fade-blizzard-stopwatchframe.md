# Post-mortem: Feature: Fade Blizzard StopwatchFrame
Date: 2026-12-24. Runs: 9 (budget 3), 3 wasted. Ledger: Tools/tests/framegallery.md, Tools/tests/gametimers.md

## Runs (from the queue's history)
  run 1 qeb43 framegallery  | why first | answers: Q1 what each of 11 skipped frames looks like; Q2 which show without a real event | forever STOPPED pass=7 fail=1 skip=0  WASTED (stopped)
  run 2 q08c8 framegallery 3 4 5 6 7 8 9 10 11 | why test-bug | answers: Q1 what frames 3-11 look like without the timer in the shots; Q2 which show without a real event | forever DONE pass=4 fail=0 skip=5
  run 3 q6ea6 gametimers  | why next-build | answers: Q1 reveal on open; Q2 running rule; Q3 countdown fade; Q5 the new Timers-page box is clear and clickable | forever STOPPED pass=9 fail=7 skip=0  WASTED (stopped)
  run 4 q9494 gametimers  | why test-bug | answers: Q1 reveal then fade; Q2 running rule; Q3 countdown fade; Timers box clear and clickable | forever DONE pass=16 fail=1 skip=0
  run 5 q84f9 gametimers reveal | why new-question | answers: Q1 how long after /stopwatch the faded frame comes up (run 4: past 3 s, then up at 5 s) | forever DONE pass=2 fail=1 skip=0
  run 6 qcf1a gametimers full | why confirm | answers: Q1 reveal timing windows; Q2 running rule; Q3 countdown fade; Timers box, all in one run | forever DONE pass=16 fail=1 skip=0  WASTED (test-bug)
  run 7 qd514 gametimers reveal | why test-bug | answers: Q1 reveal up within 2.5 s and gone by 9.5 s, real seconds | forever DONE pass=3 fail=0 skip=0
  run 8 qd921 gametimers menu | why next-build | answers: the box is on the new Show Advanced tab, clear and clickable, and gone from the Show tab | forever DONE pass=4 fail=0 skip=0
  run 9 q0d78 gametimers menu | why next-build | answers: the second box is clear, its click writes and clears the Stopwatch row rule | forever DONE pass=8 fail=0 skip=0

## What went wrong
- Run 3 (q6ea6): every fade step failed. StopwatchFrame and TimerTracker were never on the managed list, and the offline check never looked at the list.
- Runs 4, 5, 6: the reveal timing windows were guessed three times (within 3 s, 1.5 s, 2 s). The real fade-in is 1.25 s. In run 6 a screenshot inside the sampling loop held it 1 to 2 s, so loop index x 0.25 was not seconds.
- Runs 1 and 3 were stopped: the gallery's first run and the run 3 menu step (a string passed to r:Overlaps, a kit error).
- Twice I said a run was queued when the add had not queued; a chained add failed silently.
- Runs 8 and 9 came from moving the checkbox to Show Advanced and adding a second box on request: next-build, not waste.

## What would have caught it before the run
- An offline check that GameTimersFind adds both frames to the managed list (would have caught run 3).
- One run that logged alpha over time on a real clock, then windows set from it (would have saved runs 5 to 7).
- Reading how rows reach frames (Frames.lua scanners) before planning the row.
- Verifying the add with `testqueue.py list` before saying queued.

## Changes made because of it
- Tools/offline/gametimers.lua:100-107: asserts both frames reach ns.AddFoundFrame on both clients.
- Dev/GameTimersTest.lua reveal step: samples on GetTime(), windows from the measured timeline.
- .claude/skills/test/SKILL.md (step 2 list, after "How the game fades what you wait for"): two lines, managed-list rule and measured timing windows.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
