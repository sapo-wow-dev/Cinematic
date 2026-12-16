# Post-mortem: BlizzThreatPlates-Forever support
Date: 2026-12-16. Runs: 5 (budget 3), 2 wasted. Ledger: Tools/tests/blizzthreatplates.md

## Runs (from the queue's history)
  run 1 q0b35 btpsupport  | why first | answers: Q1 target name hides/returns with bar; Q2 name-only; Q3 own bar styles; Q4 threat numbers in a fight, nothing blocked; Q5 names-only setting and addon's saved copy back exactly; Q6 sleeping plates wake with parts right | forever DONE pass=19 fail=1 skip=3
  run 2 qc830 addonkit BlizzThreatPlates-Forever | why new-question | answers: Q7 any other Cinematic feature differs with it loaded | forever DONE pass=11 fail=0 skip=20  WASTED (test-bug)
  run 3 q0863 btpsupport  | why test-bug | answers: Q1 hidden plates in CineMode (default style); Q6 sleeping plates wake with parts right; Q5 the plate settings come back exactly (EnemyTotems, FriendlyPlayerPets didn't in q0b35) | forever DONE pass=3 fail=0 skip=4  WASTED (test-bug)
  run 4 q9138 btpsupport  | why test-bug | answers: Q1 hidden plates in CineMode (default style); Q6 sleeping plates wake with parts right; Q5 EnemyTotems and FriendlyPlayerPets come back | forever DONE pass=10 fail=2 skip=0
  run 5 q192f btpsupport full | why confirm | answers: Q6 sleeping friendly players' plates wake with parts right; Q4 and Q1 re-proven in one run; Q5 addon's own settings back | forever DONE pass=26 fail=0 skip=0

## What went wrong
- Run 1 (q0b35): the crowd wait for "players with a target" sat for ever in Stormwind (it read `UnitExists(unit .. "target")`, which said no with 1450 target names up). Three steps skipped by the user; hidden and sleep unanswered.
- Run 2 (qc830, addon kit): not wasted by the run itself, but judged against the 2026-12-12 baseline, which was stale for this character, so 59 differences meant nothing until a baseline from the same run's none stage was saved.
- Run 3 (q0863): my first fix still read `plate.namePlateUnitToken`, nil on these plates (40 plates, 0 players), so the wait sat again. The fix was put in without any number from the game to check it against; the user saw the stuck box.
- Run 4 (q9138): not wasted, but its wake count was a test bug (counted every sleeping plate, 19 of 39 woke because the other 20 were enemy and NPC plates), and it surfaced the kit's put-back bug (four plate settings left wrong), which another session fixed in Core.lua.

## What would have caught it before the run
- Runs 1 and 3: the rehearsal's stand-ins did what I assumed the game does (a unit token on every plate, `UnitExists` true for a plate's target), so the wait passed offline. One look at the plate code (`Plates/PlateSleep.lua`, Effects.lua read the unit as `plate.namePlateUnitToken or plate.UnitFrame.unit`) said the token can be missing; a log line with the wait's own numbers in the FIRST version would have shown "0 players" at once.
- Run 4's wake count: the sleep step's own plan should have asked which sleeping plates have a reason to wake.
- Run 2: `diff.py all` (the same run's none stage) was the right judge from the start; I judged against the old baseline file first.

## Changes made because of it
- Tools/offline/blizzthreatplateskit.lua:82: `UnitExists` is false for every plate, as the game said (q0b35); the old wait now fails the rehearsal (proved by putting it back). A third plate that stays asleep is in the rehearsal, so the wake count can't pass by counting enemy plates.
- Dev/BlizzThreatPlatesSupportTest.lua:163 (Off): looks once and logs its numbers, never waits; :183 (Hidden) and the Sleep step: the crowd wait comes after CineMode is on, where run 1 saw the names.
- Dev/TestSteps.lua (the other session, from the user's complaint): the crowd wait is now `Steps.Need "crowd"`: unit from the unit frame, live numbers in the box and the log every 10 s, "Can't do it". Every test waiting for a crowd uses it.
- Core.lua `ns.ApplyCVarSet` (the session "Kit plate setup puts 4 plate settings back wrong"): reads yours before the first write and writes Minions first; Tools/offline/minionscascadematrix.lua pins it (16 cells).
- Still open: the rehearsal with `plate.namePlateUnitToken` left nil reads "0 reachable" offline (the stand-in, not the game); it would need a look in Tools/offline/wow.lua before the rehearsal can pin the unit lookup itself. TestSteps' own check (Tools/offline/teststeps.lua) is where that pin belongs.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug (runs 1 and 3: the wait; run 4: the wake count); game-fact for run 2's stale baseline
