# Post-mortem: Addon support report
Date: 2026-12-28. Runs: 6 (budget 3), 4 wasted. Ledger: Tools/tests/blackthornes-farmer.md

## Runs (from the queue's history)
  run 1 qd876 farmersupport  | why first | answers: Q1 does the clash leave a bar at 0 in game with neither addon hiding it; Q2 fix off a living mob's bar stays gone, fix on it comes back; Q3 a body's bar stays hidden with the fix on | forever DONE pass=9 fail=0 skip=0
  run 2 qcc4d farmersupport  | why new-question | answers: Q4 windows hide, stay hidden and come back; Q5 folded buttons; Q6 counts follow plates and names; Q7 lights handed over by the pick; Q8 every setting back after the test | forever STOPPED pass=1 fail=0 skip=4  WASTED (stopped)
  run 3 qe48b farmersupport  | why test-bug | answers: Q4 windows hide, stay hidden and come back; Q5 folded buttons; Q6 counts follow plates and names; Q7 lights handed over by the pick; Q8 every setting back after the test | forever DONE pass=24 fail=2 skip=0  WASTED (test-bug)
  run 4 q5346 farmersupport  | why test-bug | answers: Q9 the 3D face fades with its window; Q6 counts go with hidden plates; Q7 the lights handed to Quest Vision and back | forever DONE pass=15 fail=2 skip=0  WASTED (test-bug)
  run 5 qc4a7 farmersupport  | why test-bug | answers: Q6 counts go with hidden plates and stay by names kept up | forever DONE pass=5 fail=1 skip=0  WASTED (test-bug)
  run 6 q273c farmersupport  | why test-bug | answers: Q6 second half: counts stay by names kept up with the plates hidden | forever DONE pass=6 fail=0 skip=0

## What went wrong
- qcc4d: the setup waited for the arrow's travel steps, which Farmer hides for near places, and gave the user pointless clicks.
- qe48b: useful (Q4, Q5, Q8 answered), but the lights step ran out of CineMode, where the player's Quest Vision is off, and the counts step had plates kept up. The 3D face left on screen passed: the step read only the windows' alpha.
- q5346: useful (Q7, Q9), but the player's Nearby enemies row kept every plate up. qe48b's failure had been put down to a target without checking.
- qc4a7: turning every row off took All names too, which every names row needs.

## What would have caught it before the run
The offline rehearsal, had it used the player's saved settings: each failure repeated there once they were put in (outsideCineQuest, plateAlwaysNearbyEnemies, nameAlwaysAllNames). Dev/FlareUIPlateFadeTest.lua already had a note on Nearby enemies, from qd33e.

## Changes made because of it
- Dev/TestSteps.lua, Steps.PlatesDown(r, names): one shared way to have plates hidden, or names up alone, whatever the player's rows say. farmersupport uses it.
- Tools/offline/farmerrows.lua: the rehearsal has those three settings as the player's, and fails without the fixes.
- farmersupport's face step reads each 3D model's own alpha. The addon kit's own check for models left on screen is in the session Why addon support misses 3D portraits.
- Not done: having every rehearsal load the player's saved settings by itself. It would need the offline kit to read them for any test.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
