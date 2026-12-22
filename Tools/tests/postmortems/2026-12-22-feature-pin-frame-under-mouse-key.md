# Post-mortem: Feature: pin frame under mouse key
Date: 2026-12-22. Runs: 6 (budget 3), 2 wasted. Ledger: Tools/tests/pinframe.md

## Runs (from the queue's history)
  run 1 q9ed7 pinframe  | why first | answers: Does the pin override a frame hidden by its key and bring its followers up; does the real key resolve the minimap under the mouse; does the ripple show | forever DONE pass=13 fail=0 skip=0
  run 2 qbf77 pinframe  | why missed-state | answers: Does the ripple really show around the minimap, bar 1 and after the real key | forever DONE pass=16 fail=0 skip=0  WASTED (test-bug)
  run 3 qa261 pinframe  | why test-bug | answers: Is the ripple a visible rounded gold ring around only on-screen frames; what was the stray box | forever DONE pass=16 fail=0 skip=0  WASTED (test-bug)
  run 4 q16e7 pinframe  | why test-bug | answers: one clean ring round the minimap cluster, no stray ring; bar rings readable | forever DONE pass=16 fail=0 skip=0
  run 5 q4c62 pinframe  | why next-build | answers: Do the new stepped rings (3 per frame, alpha rise then fall, start delays) show in game and read sharp; does the wave start frames left to right; does let go play silver-blue rings; do the pin rings finish and hide | forever DONE pass=20 fail=0 skip=0
  run 6 q9aa2 pinframe  | why new-question | answers: Is the ring now thin and smooth like the lab (256 px texture, 1.5 unit line); does one ring show where a bar and its art share a spot | forever DONE pass=20 fail=0 skip=0

## What went wrong
- Run 2: the shots were taken after the 0.6 s ripple had already finished, so "frame shown and playing" passed with
  nothing seen; the ripple was also a tooltip-border backdrop, not a ring.
- Run 3: rings showed on parked and nested frames (the real Minimap, every clock and button); only a shot showed it.
- Run 6 (and the user's complaint after run 5): the game's ring texture (64 px, 3 px line, ~6 px glow each side) was
  never compared with the lab's ring (thin canvas stroke), so the game looked thicker and blockier than the lab
  the user had chosen from. The lab was prettier than the game, which the mock rule forbids.

## What would have caught it before the run
- Drawing the lab's ring from the game's own generator numbers: the thickness and the pixelation show offline.
- A shot taken inside the ripple's real time (the test now slows it 5x and sleeps into it).

## Changes made because of it
- Tools/pin-ripple-lab.html:58 (makeTex): the lab builds its ring from the same numbers as Media/make_pin_ripple.py:11-15
  (256 px, 1.5 unit line, 2.5 unit glow), so a look the user picks in the lab is the look the game draws.
- Dev/PinFrameTest.lua (RippleOn): logs each ripple's frame, place, direction, start and ring count, and a verdict
  waits for the pin rings to finish; shots are taken 0.5 to 1 s into a 5x slowed ripple.

## Cause
cause: test-bug
