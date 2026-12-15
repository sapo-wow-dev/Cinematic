# Post-mortem: Nameplate minions/minor settings display
Date: 2026-12-15. Runs: 3 (budget 3), 1 wasted. Ledger: (none)

## Runs (from the queue's history)
  run 1 q512b minionplates  | why first | answers: Does the game's Minions setting (and Minor) decide the plate of a summon an enemy NPC made? Four cells Minions x Minor, read by GUID untargeted; also the summon's type/class/controlled facts | forever DONE pass=5 fail=0 skip=0  WASTED (test-bug)
  run 2 q9f0a minionplates  | why test-bug | answers: Does the game's Minions setting (and Minor) decide the plate of a summon an enemy NPC made? Four cells Minions x Minor, read by GUID untargeted, with an all-on control | forever DONE pass=2 fail=1 skip=0
  run 3 q7f0d minionplates  | why missed-state | answers: Why was the totem's plate NONE with everything on (range, view, or totems get no untargeted plate)? Then, if the control holds: does Minions or Minor decide an NPC totem's plate? | forever DONE pass=6 fail=0 skip=0

## What went wrong
- run 1 (q512b): the step accepted any attackable NPC as "a summon"; the user targeted a wild Stonetusk Boar. Plate NONE in all four cells, with nothing to tell "hidden by the setting" from "out of range or view". Wasted.
- run 2 (q9f0a): a Totem was targeted (Strength of Earth Totem II), but with everything on its plate was NONE untargeted, so the control failed and the cells never ran. The cause was not logged (range, view, or the plate list), so run 3 had to ask it. In run 3 the same totem's plate was up in all four cells (nothing known about why it was missing in run 2).
- run 3 (q7f0d): answered. Plate THERE in all four Minions x Minor cells; UnitIsMinion false for the totem.

## What would have caught it before the run
- Run 1: the step's own check. A summon had to be named by something the API gives (creature type Totem), not "attackable and not player-controlled". Nothing offline could check it; it needed a line of thought about what the check lets through.
- Run 2: logging the totem's plate while targeted, its visibility and the plate list in the first run, with the control cell from the start. A probe with a "cell reads NONE" outcome needs a control in the same run.

## Changes made because of it
- Dev/PetPlateTest.lua:181: step near accepts only creature type Totem.
- Dev/PetPlateTest.lua:260: the all-on cell is a control, failing with its reason instead of logging four meaningless NONE lines.
- Dev/PetPlateTest.lua (steps near and clear): logs the plate while targeted, visibility, plate count and every plate's name untargeted.
- No kit or queue change: a generic rule ("a presence probe needs an all-on control cell") is a design habit, not something the kit could check; it would need a Define field naming the control cell, not built.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
