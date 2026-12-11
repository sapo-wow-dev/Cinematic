# Shoulder Cam Follow HUD: each row's own Up/down and Left/right (mock A + C)

Feature (2026-12-11, the user): every Follow HUD row has its own Up/down and
Left/right; Left/right flips with the shoulder; every frame goes from its own
place, never another's (the PRD no longer lines up under the cast bar). Mock C:
one Frames table led by All frames (Height (all) + a new All frames Left/right,
shoulderCamFramesAcross), Follow strength on the Calibrate tab, Lowest point under
Vertical offset, the Set Up card's picks before its buttons.

Offline: Tools/offline/shoulderfollowmatrix.lua (own-place, 8 cells; prd-cast-gate
re-pinned), Tools/offline/shoulderdrivematrix.lua (setting, slider cells). In game:
shoulderpage ownplace (Dev/ShoulderCamTest.lua), follow, page.

## Runs

- qbff4 (run 1, first): ownplace 6/6 PASS. Own values move only their frame, the
  left shoulder mirrors, the row's two sliders side by side.
- qcba4 (run 2, next-build: mock C): 18/21. page and follow PASS (Lowest point under
  Vertical offset, floor held). ownplace: 3 FAIL, on the right shoulder nothing moved
  for 4 s after r:Set while settled; the left shoulder's swap woke it and it was right.
  Fix: the Follow HUD sliders wake the follower (ns.ShoulderFollowWake); the test
  moves the real sliders.
- q8ec9 (run 3, next-build): 9/10. Every slider move PASS at once (cast +100/+40,
  PRD -60, All frames +30 on both). FAIL: the left shoulder's step still used r:Set
  (no wake): nothing in 1.5 s. The probe's r:Set moved in 0.5 s the same run.

- q16a4 (run 4, test-bug): 10/10 PASS. Left shoulder through the slider: -99.8.
  Shots read: the Follow HUD tab (All frames over the rows, columns aligned, the
  "Needs Turn to enemy" hint beside the greyed tick) and the Calibrate tab (Follow
  strength above Your forms), nothing overlapping.

## Reevaluation before run 4

Broke: nothing in the feature: the one fail is the test changing a value the way no
player does (r:Set, no wake), left in one spot after run 3 moved the rest to sliders.
Unknown: why the resting driver sometimes takes up an unwoken setting in 0.5 s and
sometimes not in 4 s (DRIVE lines: asleep, looks about 1 s apart, steady). Offline it
always takes it up within 1 s (shoulderdrivematrix setting cell). Not a player path
now that every Follow HUD slider wakes the follower; left as a question, not a fix.
Covers: run 4 is ownplace alone with the left shoulder's change through the slider:
the last verdict that hasn't passed through a player's path.
