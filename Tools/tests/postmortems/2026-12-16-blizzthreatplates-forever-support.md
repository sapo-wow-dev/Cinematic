# Post-mortem: BlizzThreatPlates-Forever support
Date: 2026-12-16. Runs: 7 (budget 3), 2 wasted (6 and 7 were for the test kit and a game fact, not for this feature). Ledger: Tools/tests/blizzthreatplates.md

## Runs (from the queue's history)
  run 1 q0b35 btpsupport  | why first | answers: Q1 target name hides/returns with bar; Q2 name-only; Q3 own bar styles; Q4 threat numbers in a fight, nothing blocked; Q5 names-only setting and addon's saved copy back exactly; Q6 sleeping plates wake with parts right | forever DONE pass=19 fail=1 skip=3
  run 2 qc830 addonkit BlizzThreatPlates-Forever | why new-question | answers: Q7 any other Cinematic feature differs with it loaded | forever DONE pass=11 fail=0 skip=20  WASTED (test-bug)
  run 3 q0863 btpsupport  | why test-bug | answers: Q1 hidden plates in CineMode (default style); Q6 sleeping plates wake with parts right; Q5 the plate settings come back exactly (EnemyTotems, FriendlyPlayerPets didn't in q0b35) | forever DONE pass=3 fail=0 skip=4  WASTED (test-bug)
  run 4 q9138 btpsupport  | why test-bug | answers: Q1 hidden plates in CineMode (default style); Q6 sleeping plates wake with parts right; Q5 EnemyTotems and FriendlyPlayerPets come back | forever DONE pass=10 fail=2 skip=0
  run 6 q075a kitparts | why first | answers: the shared steps library (Cine, outOfFight need, crowd read, plate watch) runs in the game with counts that add up | forever DONE pass=6 fail=0 skip=0 (40 plates, 40 reachable, 24 players; a plate's unit found through its frame)
  run 7 q4a65 platecascade | why new-question | answers: does the game rewrite a plate kind's pets, guardians and totems when its Minions setting is written (Q5's cause) | forever DONE pass=8 fail=0 skip=0: YES, both sides, at once (Minions 1: kids 1 0 1 -> 1 1 1; Minions 0: -> 0 0 0)
  run 5 q192f btpsupport full | why confirm | answers: Q6 sleeping friendly players' plates wake with parts right; Q4 and Q1 re-proven in one run; Q5 addon's own settings back | forever DONE pass=26 fail=0 skip=0

## What went wrong
- Run 1 (q0b35): the crowd wait for "players with a target" sat for ever in Stormwind (it read `UnitExists(unit .. "target")`, which said no with 1450 target names up). Three steps skipped by the user; hidden and sleep unanswered.
- Run 2 (qc830, addon kit): not wasted by the run itself, but judged against the 2026-12-12 baseline, which was stale for this character, so 59 differences meant nothing until a baseline from the same run's none stage was saved.
- Run 3 (q0863): my first fix still read `plate.namePlateUnitToken`, nil on these plates (40 plates, 0 players), so the wait sat again. The fix was put in without any number from the game to check it against; the user saw the stuck box.
- Run 4 (q9138): not wasted, but its wake count was a test bug (counted every sleeping plate, 19 of 39 woke because the other 20 were enemy and NPC plates), and it surfaced the kit's put-back bug (four plate settings left wrong), which another session fixed in Core.lua.

- Runs 6 and 7 (this session's own): run 6 proved the new library in a minute; run 7 was needed because runs 1 and 4 could say WHAT was left wrong but not WHY, and the log could not tell the game's cascade from our own write. A probe that writes only the game's setting and reads the rest answered it in one run. It should have been queued at run 1, when EnemyTotems and FriendlyPlayerPets first came back wrong (two failing values, no own write named in the log).
- Reading the other session's work: a "check the log" after run 4 found the fix already in Core.lua and the ledger already answered; I traced Q5 and Q6 again before reading the ledger and the working tree's diff first.

## What would have caught it before the run
- Runs 1 and 3: the rehearsal's stand-ins did what I assumed the game does (a unit token on every plate, `UnitExists` true for a plate's target), so the wait passed offline. One look at the plate code (`Plates/PlateSleep.lua`, Effects.lua read the unit as `plate.namePlateUnitToken or plate.UnitFrame.unit`) said the token can be missing; a log line with the wait's own numbers in the FIRST version would have shown "0 players" at once.
- Run 4's wake count: the sleep step's own plan should have asked which sleeping plates have a reason to wake.
- Run 2: `diff.py all` (the same run's none stage) was the right judge from the start; I judged against the old baseline file first.

## Changes made because of it
- Tools/offline/blizzthreatplateskit.lua:82: `UnitExists` is false for every plate, as the game said (q0b35); the old wait now fails the rehearsal (proved by putting it back). A third plate that stays asleep is in the rehearsal, so the wake count can't pass by counting enemy plates.
- Dev/BlizzThreatPlatesSupportTest.lua:163 (Off): looks once and logs its numbers, never waits; :183 (Hidden) and the Sleep step: the crowd wait comes after CineMode is on, where run 1 saw the names.
- Dev/TestSteps.lua:86 `Steps.Need` (from the user's complaint that simple steps fail run after run): the crowd wait is `Steps.Need "crowd"`: unit from the unit frame (`Steps.UnitOf`, :63), live numbers under the box once a second (the kit's new `Run:Sub`, Dev/TestKit.lua:1373) and in the log every 10 s, "Can't do it". Also `Steps.Cine` (:37), `Steps.WatchParts` (:186), `Steps.FriendRows`. btpsupport, NamesAlone and PlatePage use them; Tools/offline/teststeps.lua (25 checks) pins each, including the plate with no namePlateUnitToken; /cine debug kitparts (Dev/StepsCheckTest.lua) proves them in the game (q075a).
- Tools/hooks/pre-commit:139 and Tools/offline/stepslint.py: a Dev test can't add its own Cine, Crowd, friend rows or fixed world wait (127 old copies in Tools/offline/stepslint-baseline.txt, only go down).
- Dev/PlateCascadeTest.lua (/cine debug platecascade, q4a65): the probe that proved the Minions cascade; the rule is `forever.cvar.minions-write-moves-pets-guardians-totems` in Tools/engine/rules/ui-frames.lua. Tools/offline/platecascadeorder.lua models it and shows the code before Core.lua's fix failing as q0b35 did.
- Core.lua `ns.ApplyCVarSet` (the session "Kit plate setup puts 4 plate settings back wrong"): reads yours before the first write and writes Minions first; Tools/offline/minionscascadematrix.lua pins it (16 cells).
- The unit lookup pin is Tools/offline/teststeps.lua (a plate with a nil namePlateUnitToken is found through its frame), not the btpsupport rehearsal. Still open: 127 older copies of shared steps in other Dev tests (each moves to Steps.* when its test is next touched, then `stepslint.py --update`); the plan's before/after count of test-bug runs in history.jsonl is not measured yet.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug (runs 1 and 3: the wait; run 4: the wake count); game-fact for run 2's stale baseline
