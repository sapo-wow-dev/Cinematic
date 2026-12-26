# Post-mortem: Quest vision redesign
Date: 2026-12-25. Runs: 5 (budget 3), 0 wasted. Ledger: Tools/tests/quest-vision-menu.md

## Runs (from the queue's history)
  run 1 qe2c1 questmedal  | why first | answers: Q1-Q4, Q6-Q9: the ring, the bright bag, quest counts in a fight, the dim, the cost | forever DONE pass=8 fail=0 skip=1
  run 2 q3967 questpage  | why next-build | answers: Q2 fade at 35%; Q10 stray marks; Q12 page in real letters, five rows on; Q13 every look on real plates; Q14 Quest Sense with CineMode on; Q15 a killed mob's burst; Q16 cost | forever DONE pass=31 fail=2 skip=1
  run 3 q42b6 questpage page world kill back | why next-build | answers: Q14 marks only while Quest Sense is lit, CineMode on; Q12 the Key box has words, no crate behind the dialogue; the medal's ring against the log after a kill; Q16 cost of a mark set again | forever DONE pass=18 fail=0 skip=0
  run 4 q4053 questpage objects | why new-question | answers: Q17 to Q20: an unknown trap lights and where the light sits, reach behind and in front, kind learned from loot, ClosestGameObjectPosition | forever DONE pass=5 fail=2 skip=0
  run 5 qf245 questpage objects | why next-build | answers: Q17, Q18: where the light sits near and far, the reach behind and in front with the asked range on each line; two quests learned from one trap | forever DONE pass=6 fail=1 skip=0
  run 6 q1487 questpage answer | why next-build | answers: Q21 to Q24: Quest Sense's animation | forever STOPPED pass=1 fail=0 skip=0
  run 7 qc6a6 questpage answer | why user-redo | answers: Q21 to Q24 | forever DONE pass=6 fail=0 skip=0

## What went wrong
- Run 6 wasted: the step waited for a quest mob before anything else, and the user stood in Stormwind. Only the marks need a mob.
- Run 4 avoidable: our own light, under the object's nameplate, asked for its own GetPoint. The game refuses that, so nothing was drawn,
  Cinematic stopped itself, and the walk's distances had to be measured again. The queue counted it as a good run.
- Runs 1 to 3 proved Quest Sense on mobs only. The user found the object half not working, at a trap.

## What would have caught it before the run
- Run 4: the engine rule forever.plate.region-restricted, known since 2026-12-02. The offline stand-in let the read through.
- The object half: a step at a quest object in run 2, since questglow-lock.md (Q6) already said a trap counts only with its tooltip up.

## Changes made because of it
- Tools/offline/questobjectkinds.lua: the light's GetPoint is refused under a nameplate, as the game does; the old code fails there.
- Dev/QuestPageTest.lua (ObjectsStep): no light, or Cinematic stopped: the walk is left out, and each distance logs what's asked.
- Tools/errors/known.lua: quest-light-own-point. Tools/engine/rules/nameplates-units.lua: forever.softtarget.object-reach and
  forever.object.closest-position-nil, so neither is probed again.
- Not made: every offline check refusing measuring reads under a nameplate. Its place is Tools/offline/wow.lua, which every check uses.
- Dev/QuestPageTest.lua (AnswerStep): what runs anywhere comes first, the part that needs a quest mob last, and it can be skipped.

## Cause
cause: missed-state
