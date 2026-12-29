# Controller Forever 4.2: Keyboard Mode and new parts: test ledger

Code: Support/ControllerForever.lua, Frames.lua (ns.BarArtApart). Test: `cfkeyboard`
(Dev/ControllerForeverSupportTest.lua). Plan OK'd 2026-12-28 (bug B124).

## Known, no game needed
- Read from v4.2.8: it sets the game's bars to alpha 0 twice a second in
  Keyboard Mode (KeyBars.lua gameBars and its clock), the bags row on changes
  (KeyCorner.lua gameBags). Its bars fade as holders (bars.fade, on a change).
- Offline (Tools/offline/controllerforever.lua 7-9): our fades never bring the
  held bars up; each part in its row; proc art, DoT glows and lockouts too.

## Questions
- Q1 The game's own bars, and bar 1's art, never drawn over its bars while ours
  fade, in Keyboard Mode (every frame watched).
- Q2 Each of its bars fades with its game row, and comes back.
- Q3 Each new row (compass, info bar, My Keys, rotation strip, orbs, arcs,
  target marker) hides its frame and gives it back.
- Q4 Addon kit: no frame NOT COVERED, no undeclared difference.

- Q5 With CineMode on through a login, no part of its is left at 0 (the login
  veil: Support/ControllerForever.lua VeilRule).

## Runs
- qeca9 (2026-12-28, Forever, 27 PASS / 7 FAIL): Q1 PASS (0 of ~2000 frames with
  a game bar or bar 1's art up, CineMode on and off too). CineMode hides its
  bars and brings them back. The 7 FAILs were the test's: it read each fade at 1.2 s
  (the player's takes 1.5 s, and out of CineMode a row's key starts it late);
  its welcome window was over 2 shots. FOUND: compass, info bar and both orbs
  stuck at 0 (Q5): its login veil put our CineMode 0 back as their own alpha.
  Fixed (offline 10, red before). Not shown in the run: My Keys, rotation strip.
- qcc3a (2026-12-28, Forever, 34 PASS / 0 FAIL, 4 shots looked at): Q1, Q2, Q5
  PASS; Q3 PASS for compass, info bar, both orbs, arcs and target marker. Its
  reload logged in with CineMode on. Not shown, so only proven offline: My Keys,
  rotation strip, bars 4-8, pet, DoT glows, proc art, lockouts.
- q2bb7 (2026-12-28, addon kit): CUT-OFF, nothing of it judged. Its ready recipe asked
  for the gamepad UI on; that reloads the UI, and no pick-up was saved.

## Reevaluation before run 4
- Broke: the ready recipe's guide told the user to switch the gamepad UI on, which reloads by itself, without saving the pick-up. The run could not get past that step with the gamepad UI off; earlier kit runs had it on already.
- Unknown: whether any frame it draws in gamepad mode is NOT COVERED with v4.2.8, and whether any game function or frame differs from the baseline undeclared.
- Covers: the recipe now saves the pick-up and has one button for the switch; the kit runs its probes and rows again in the step after the reload, which answers both unknowns in this one run.
- q7f8a (2026-12-28, addon kit, DONE 14 pass / 0 fail / 20 skip): Q4 PASS for frames (0 NOT
  COVERED; both orbs hide and come back). Its 68 "differences" compare the gamepad UI off
  (baseline) with it on. The shots showed two things no verdict caught: LB, RB
  and the sticks never drawn (Q6), and its D-pad and face buttons up with the
  Gamepad action bars row hidden (Q7; in q6dd5, v3.9.68, they went).

- Q6 Its bind buttons come up after a login with CineMode on. Cause found offline
  (controllerforever 11, red before): our 0 under its login veil, and its
  fadeOne leaves a piece at 0 alone. q6c32's "keeps them at 0 itself" was wrong
  (its dim nil, its fade at 1). Fixed in VeilOver, to prove with CineMode off
  at login as the control.
- Q7 Why the D-pad and face buttons stay up with the row hidden: the game's bar
  not faded by us, or its picture not following it.

- q7526 (2026-12-28, cfpadrow, 3 PASS / 5 FAIL): NOTHING of Q6 or Q7 judged: the solo
  banner ("click here to bring the rest back") was clicked beside the test's
  Reload, so Controller Forever wasn't loaded from step 3 on. Its "login with
  CineMode off" had it on as well (the key's off doesn't last a reload). Without
  the addon the game's bar does fade with its row (0.00).
  Fixed: no clickable solo banner while a test runs (Dev/AddonTest.lua); the
  test uses CineMode's own switch and stops if the addon is gone.

- qf3c4 (2026-12-28, cfpadrow, 8 PASS / 0 FAIL): Q6 PROVEN: LB, RB, L3, R3, ST and SE at
  1.00 after a login with CineMode on, as after one with it off; seen in the shots.
  Q7 ANSWERED, no bug of ours: with the row hidden the game's bar is at 0.00 by
  1 s and only CinematicDev writes it; its picture went 1 to 0 between 0.5 and
  1 s later (its clock runs once a second while paused). q7f8a's shot was most
  likely taken inside that second. Both gone in the shot, both back after.

- Open, for the next Controller Forever run (not worth one alone): with Keyboard Mode
  turned on while CineMode hides the bars, do the game's invisible buttons let clicks
  through all fight (card 2026-12-29-clicks-mouse-off)? Does any of its parts show for
  a frame as its login fade ends (card 2026-12-29-cf-veil-end)? Offline: both fixed.
