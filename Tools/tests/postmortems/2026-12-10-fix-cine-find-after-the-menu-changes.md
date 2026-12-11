# Post-mortem: Fix /cine find after the menu changes
Date: 2026-12-10. Runs: 6 (budget 3), 2 wasted. Ledger: Tools/tests/find-ids.md

## Runs (from the queue's history)
  run 1 q17b2 findtabs  | why next-build | answers: Do Look box tab ids (Size/Border/Bar) and the Bar tab's last rows land in sight? Does find land from the Style hub, another line and the window shut? Do PRD keep-up rows, Tint Zones, Nameplate Style row drawers, editor markers and a tabOn id land? Do the showInHighlight/handleNames switches glow in game (offline can't tell)? | forever DONE pass=22 fail=3 skip=0
  run 2 q9791 findtabspad  | why new-question | answers: With the gamepad UI on and Settings shut, does /cine find prdBack open Personal Resources' Look box (the user's case: it stopped on the Style tab's overview), after ShowMatch's one reopen? | forever DONE pass=2 fail=1 skip=0
  run 3 q1773 findtabs prdlook kinds off | why next-build | answers: Does prdPowerHeight show the Size tab from its top? Do showInHighlight and handleNames now land (both FAIL in q17b2)? Does the off step pass on its own? | forever DONE pass=16 fail=0 skip=0
  run 4 q930d findtabspad shut | why next-build | answers: Q7 with the gamepad UI on: do all three finds pass, the Size tab shown from its top? | forever DONE pass=2 fail=1 skip=0  WASTED (test-bug)
  run 5 qc9a0 findtabspad shut | why test-bug | answers: Q7 page scroll (box tabs in sight for prdPowerHeight), Q8 (prdBack's bar in sight, gamepad on, from shut) | forever DONE pass=2 fail=1 skip=0  WASTED (test-bug)
  run 6 q184d findtabspad shut | why test-bug | answers: Q8 in the log, not only the shot: prdBack whole once the find has settled (gamepad on, from shut) | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Run 2 (q9791): the new "cut" check was too strict. It counted 3 px of a frame's own room under its slider as cut,
  though the screenshot showed the slider whole.
- Run 4 (q930d): two things. The test checked a fixed 1.5 s after the find. With the gamepad UI on and the window
  shut, find reopens the window and takes longer, so it was still scrolling. The run also found a real miss: a Look
  slider's find covered only its title, so the bar stayed under the box's footer (the screenshot showed it).
- Run 5 (qc9a0): the fixed 1.5 s wait again. The screenshot a second later had Background whole.

## What would have caught it before the run
- Reading the find's own timing: it settles after 3 still looks, up to 3 s, plus the reopen. A fixed 1.5 s was always
  shorter than that from a shut window. The offline stand-in runs C_Timer at once, so it can't show this.
- For the title-only span: the offline findcheck measured the found frame (the title) and called it "ok". Checking
  edges.bottom offline would have flagged it, but the stand-in doesn't lay out a Look box's list, so it couldn't
  have told cut from whole.

## Changes made because of it
- Dev/FindTabsTest.lua:93-101: Find waits for the find to say it settled (ns.findSettledAt, set at Options.lua:2550
  and Options.lua:2629), 5 s at most, and logs how long it took, in place of the fixed 1.5 s.
- Dev/FindTabsTest.lua:131: the cut check measures the whole span (edges.bottom), not just the found frame.
- The cut check's slack: a quarter of the control's height or 6 px (run 2).

## Cause
cause: test-bug
