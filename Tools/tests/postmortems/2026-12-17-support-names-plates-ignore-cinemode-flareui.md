# Post-mortem: Support: names/plates ignore CineMode (FlareUI)
Date: 2026-12-17. Runs: 3 (budget 3), 2 wasted. Ledger: (none)

## Runs (from the queue's history)
  run 1 q5ddf flareuiplatefade  | why first | answers: Do FlareUI's plate holders fade in CineMode and come back; are the game's plates counted hidden under them | forever DONE pass=3 fail=2 skip=0  WASTED (test-bug)
  run 2 q7590 flareuiplatefade  | why test-bug | answers: Do FlareUI's plate holders fade in CineMode and come back; are the game's plates counted hidden under them | forever STOPPED pass=0 fail=1 skip=0  WASTED (stopped)
  run 3 q7a2d flareuiplatefade  | why setup | answers: Do FlareUI's plate holders fade in CineMode and come back; are the game's plates counted hidden under them | forever DONE pass=3 fail=2 skip=0

## What went wrong
- q5ddf: FlareUI was off for the character and its Nameplates module was never checked; step 1 logged only "0 holders" and later steps passed on "0 of 0".
- q7590: queued without reading FlareUI's saved settings; its Nameplates switch was off, so the test stopped at step 1.
- q7a2d (not wasted): module on and ready, but the only game plate was a friendly NPC in Stormwind, 0 holders; the test could not tell "FlareUI leaves this plate type to the game" from "our lookup is wrong".

- Runs 4-13 (not in the table above): the test was reworked each round for reasons readable from the code. qc184: plates the support missed (the late claim, now hooked). qfa06: a wolf attacked, the camera moved when CineMode went off. q5a01: the 0.95 bar (FlareUI's own look is 0.8) and "Cinematic asked 1" on every plate. qd33e: the Enemies in yd row (default on) kept the near plates; a wrong bar at the end. qd3fc: a FontString read as a table, the near mob walked off before the control. qa8d2: the name probe still unmeasured.
- Cause across them: each verdict was written from a guess about what the two addons do, then fixed one run at a time. The user asked for a plan to finish in one or two runs; runs 12 and 13 did that and settled the support.

## What would have caught it before the run
Reading FlareUI's saved settings on disk before queueing (nameplates.enabled, via lupa), and a step 1 that names its own reason. For q7a2d, a check that a hostile plate is up.

## Changes made because of it
- Before the first run, list every verdict's bar against what both addons do (their own alpha, their rules, combat, the camera), and run a stub check of the support offline (Tools/offline/flareuiplatesupport.lua exists now).
- Dev/FlareUIPlateFadeTest.lua step 1: logs the module switch, ready, standing down and plate count; aborts with the reason when the module is off or no plate is up.
- Dev/FlareUIPlateFadeTest.lua step 1 (line 85): aborts when no hostile plate is up, and logs per game plate its unit, attackable, whether FlareUI holds it and whether its gamePlate matches.
- Preflight, my side: read nameplates.enabled from WTF/Account/*/SavedVariables/FlareUI.lua with lupa before queueing (done for run 3).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: setup
