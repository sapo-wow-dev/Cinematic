# Post-mortem: Forever buff frame tainted by CinematicDev (secret expirationTime)
Date: 2026-12-16. Runs: 3 (budget 3), 1 wasted. Ledger: (none)

## Runs (from the queue's history)
  run 1 q3494 padclose buffbase buffpad buffstop buffcast | why first | answers: Which slot the buff frame or the gamepad controller reads does our code write (issecurevariable), and is it the safety stop's restore (q6737) or our controller window (qb2ea)? Does the game's own UNIT_AURA update then error? | forever DONE pass=11 fail=0 skip=1  WASTED (test-bug)
  run 2 q3c51 padclose buffcast | why test-bug | answers: the game's own buff update after your cast runs with no buff frame error and no addon-written slot; how many aura updates a recast sends | forever DONE pass=3 fail=0 skip=0
  run 3 qee76 padclose buffcast | why missed-state | answers: the game's own buff update after a cast runs with no buff frame error and no addon-written slot, with CineMode on | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Run 1 (q3494, wasted, test-bug): buffcast waited only for a new buff (addedAuras in UNIT_AURA). A recast of a buff you already have arrives as an update (full false, added 0, updated 1), so the user's cast never counted; they pressed Skip step after 75 s. The log said nothing during the wait, and the only buttons were Can't do it and Skip. The corrected check was saved mid-run, but the game had loaded the old file.
- Run 3 (qee76, missed-state): buffcast run alone after a reload and never turned CineMode on, so run 2 (q3c51) showed CineMode false and did not test the state the taint reports came from. The step's header line prints CineMode before the step runs, so run 3's log still cannot show it switching on.

## What would have caught it before the run
- Run 1: reading Blizzard's UNIT_AURA payload (updatedAuraInstanceIDs) before writing the check, or a first probe that only logged the payloads. An offline stand-in firing a refresh-shaped update at the step's listener would have shown it.
- Run 3: the CineMode-on rule (every report is with CineMode on): a step that depends on it sets it itself with ns.TestSteps.Cine, like its siblings.

## Changes made because of it
- Dev/PadCloseTest.lua:698-719: buffcast listens to UNIT_AURA for the player and treats any update as the game's buff update, logs each payload (up to 12) and how the wait ended, and has a "My buff is on" button so an unseen cast cannot strand the run.
- Dev/PadCloseTest.lua:694: buffcast turns CineMode on first (ns.TestSteps.Cine).
- Not done: the step header's CineMode value is printed before the step body runs (Dev/TestKit.lua, the "step %d %s" Say in Run:Next), so it cannot show a step's own switch. A later line after the step's Cine call would need to be added in the step; open.
- Not known: what triggers the original buff-frame taint (q6737, qb2ea). Three runs found no addon-written slot after the safety stop, our menu or a cast.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
