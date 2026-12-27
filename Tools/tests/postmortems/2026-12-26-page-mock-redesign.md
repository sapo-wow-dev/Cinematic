# Post-mortem: Page mock redesign
Date: 2026-12-26. Runs: 7 (budget 3), 0 wasted. Ledger: Tools/tests/why-changes.md, Tools/tests/why-upgrades.md

## Runs (from the queue's history)
  run 1 qfdda whytest tabs fold rest upgrades | why first | answers: Q1 picture boxes sit where the frames are, corners round; Q2 lines and labels fit in the game's fonts; Q3 Always show brings a real frame up and back; Q4 red box for a refused call | forever DONE pass=3 fail=1 skip=0
  run 2 qa303 whytest tabs fold | why next-build | answers: Q5 dim dots tell on from off; Q6 Player frame open shows Always show without scrolling; Q7 all six looks of fold | forever DONE pass=2 fail=0 skip=0
  run 3 qb97c whytest tabs upgrades | why next-build | answers: Q9 look against the approved image; Q10 right list and count; Q11 Always show leaves the open frame in place; Q12 short reasons | forever DONE pass=2 fail=0 skip=0
  run 4 qad31 whychanges dock named all report | why next-build | answers: Q13 look against the mocks, Q14 report over the log with its text selected, Q15 a real Ctrl+C says Copied, Q16 the fight in the red box, Q17 the fold's fill and a redraw's cost | forever DONE pass=64 fail=6 skip=0
  run 5 q3e99 whychanges named all report | why next-build | answers: Q15 is a real Ctrl+C seen (each key logged), and the five fixes from qad31 in game: headline whole, fill under 1.5 ms, 5 skipped at most, report clean over the log | forever DONE pass=59 fail=2 skip=0
  run 6 q4217 whytest tabs fold upgrades | why new-question | answers: Q13 the window over retail's frames: count and lists right, lines fit, Always show up and back, red box, no error | retail DONE pass=3 fail=0 skip=0
  run 7 q1b10 whychanges dock named all report | why new-question | answers: Q18 the log fits retail's window and fonts, Q19 hooks clean on its frames, Q20 one fold, 5 skipped at most, fill under 1.5 ms, Q21 the report and a real Ctrl+C | retail DONE pass=78 fail=2 skip=0

## What went wrong
Two features in one session (the window, then its Log and Report), each on two clients: 4 runs were the least. Three extra:
- Run 2: long reasons pushed Always show off the list, and two kinds of dot looked alike.
- Run 3: the picture passed its checks and the user said it looked terrible; it was rebuilt without it.
- Run 5: five faults of the Log and Report seen only in run 4 (a cut headline, the log through the report, health frames' secret alpha, a row after the fold, a raw id), and a Ctrl+C the log couldn't tell from no key press.

## What would have caught it before the run
- Run 3: the real screenshot beside the approved image before calling it done; a mock with real, overlapping frame places.
- Run 5: the offline fold check with "CineMode on" after the fold, as the game always has it, and a frame with secret alpha in the frame log; a long addon name in the drawing. All three could have been made offline.

## Changes made because of it
- Dev/WhyChangesTest.lua:61: a headline is judged by IsTruncated, not by its width alone.
- Dev/WhyChangesTest.lua:398: the Ctrl+C step logs every key the report gets and waits with no limit.
- Dev/WhyChangesTest.lua:66: the row's mark counts what an earlier test left in the session.
- Tools/offline/whychanges.lua:233, 627, 679: a slow fight, a row after the fold, a health frame drawn again.
- Memory (why-one-page): judge the real shot against the approved image before a client is called done.

## Cause
cause: missed-state
