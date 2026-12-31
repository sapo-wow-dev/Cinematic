# Post-mortem: Support: action bars vanish on druid form swap
Date: 2026-12-31. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/bar-snap-taint.md

## Runs (from the queue's history)
  run 1 q21d4 bartaint snaplayout snapui snaptoggles snapfight | why first | answers: Q1 our layout switch, Q2 a plain login, Q3 Hide UI key, Q4 action bar switches, Q5 bar 1 vanishes on a target change in a fight | forever DONE pass=5 fail=0 skip=1
  run 2 qc57c bartaint snapload snapbook snapfight | why missed-state | answers: Q5 bar 1 vanishes on a target change in a fight, Q6 the spellbook opened by our code, Q7 the other windows | forever DONE pass=2 fail=0 skip=1
  run 3 q5919 bartaint snapload snapinspect snaptalents snapfight | why missed-state | answers: Q5 Q8 Q9 Q10: do our two ways into the talents window make bar 1's placing ours; does a layout run by us; does bar 1 then lose its place in a fight | forever DONE pass=0 fail=2 skip=1
  run 4 q34ce bartaint snapload snaptalents snapclean snapback | why confirm | answers: Q11 Q12 Q13: does the calculator's fixed way back leave the bars the game's; are they laid out in a fight with nothing blocked; does the portrait button's InspectUnit leave a value of ours | forever STOPPED pass=1 fail=1 skip=0  WASTED (stopped)
  run 5 qfce7 bartaint snapload snaptalents snapclean snapback | why test-bug | answers: Q12 Q13: are the bars laid out in a fight with nothing blocked after the fixed way back; does the portrait button's InspectUnit leave a value of ours | forever DONE pass=2 fail=1 skip=0

## What went wrong
- Run 1: Quality of Life was left out, though the player's log showed it in use.
- Run 2: took a ShowUIPanel reopen for the same as the calculator's back button, which calls the window's SetTab from our code. No positive control.
- Run 3: found both causes, but its fight step's wait never ended, so the user had to skip it.
- Run 4: a warlock with a pet out. A target change lays the bars out only with no pet, so the fight tested nothing.

## What would have caught it before the run
- Runs 1 and 2: reading each feature's own call down to the game's code before queueing, and the settings in the player's log.
- Run 4: reading PetActionBar.lua's Update for what the trigger needs, and asking for it before the fight.

## Changes made because of it
- Tools/errors/known.lua:1650: the cause, with a check that refuses our code opening the talents or inspect window this way (pre-commit runs it).
- Dev/BarTaintTest.lua:372: SnapNoPet waits for no pet; snapclean counts the game's layout passes and ends by itself.

## Cause
cause: missed-state
