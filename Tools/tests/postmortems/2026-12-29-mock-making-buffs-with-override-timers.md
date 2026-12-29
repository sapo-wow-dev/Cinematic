# Post-mortem: Mock making buffs with override timers
Date: 2026-12-29. Runs: 10 (budget 3), 2 wasted. Ledger: Tools/tests/buff-ending.md

## Runs (from the queue's history)
  run 1 q233b buffending missing | why first | answers: Q9 empty place placed and readable, Q10 how a gray icon looks there, Q11 spell pictures by name, Q12 every buff's name and picture readable | forever DONE pass=3 fail=0 skip=0
  run 2 qbb54 buffending buff own gray page | why next-build | answers: Q14 own time used; Q15 gray icon: alone, in its place, after the whole row, none for one you have; Q16 the page's two lines by clicks | forever DONE pass=13 fail=1 skip=0
  run 3 q49c6 buffending buff group hand page | why next-build | answers: Q15 no gray icon for a buff you have; Q13 the picture of what's on a weapon; Q17 a group: any one, its time, last used, icon picked; Q18 the page's Or and Icon lines and pictures by ID | forever DONE pass=17 fail=0 skip=1
  run 4 q0736 buffending hand | why missed-state | answers: Q13 where the game keeps a weapon imbue, its picture and its time; is it kept and shown at its own time | forever DONE pass=7 fail=0 skip=0
  run 5 q47f5 buffending match | why new-question | answers: Q19 gone at once and back by itself with a match's rules; Q20 is a weapon's enchant readable while buffs are hidden; Q21 New buff shows an imbue's icon | forever DONE pass=4 fail=0 skip=0  WASTED (test-bug)
  run 6 qb5be buffending match | why test-bug | answers: Q20 is a weapon's enchant readable while buffs are hidden; Q21 New buff shows an imbue's icon; Q19 which part of the 4 s exit is slow | forever DONE pass=5 fail=0 skip=0
  run 7 qcc55 buffending hands fight | why next-build | answers: Q23-Q26 the buff due in a fight, own recast, weapon beside it; Q27 weapon with match rules on; Q28-Q29 whether a friend's recast can hide itself; Q30 nothing refused | forever DONE pass=9 fail=1 skip=0
  run 8 qe664 buffending hands friend | why next-build | answers: Q31 look of a buff in its own group; Q32 gone on a friend's recast and back by its time; Q33 cost; Q25-Q27 a real imbue in a fight and with match rules on, and Thorns-like buff gone within 3 s | forever DONE pass=7 fail=0 skip=0  WASTED (test-bug)
  run 9 qff76 buffending friend | why test-bug | answers: Q25 Rockbiter drawn beside a buff in a fight; Q31 look of a buff in its own group; Q32 gone on a friend's recast and back by its time | forever DONE pass=5 fail=0 skip=0
  run 10 qc76b buffending look | why next-build | answers: Q31 a buff in its own group: picture, timer, size and place as the row's; Rockbiter with its own picture in a fight | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Four features in one session (own times, When missing, groups and weapons, in fights), so more than 3 runs were due.
- Run 4 (avoidable): a weapon imbue is its own kind of enchant entry. The game's docs listed both kinds; read too fast.
- Run 5 (wasted, test-bug): run on a druid with nothing on the weapon; the step only logged that, so Q20 and Q21 stayed open.
- Run 8 (half wasted, test-bug): this character's buff row is set to show in combat, so the game's display rightly stayed
  hidden. The checks looked at what we asked for, not at what was up, and passed; only the shots showed it.
- Run 10: the display's icon was smaller than the row's and the weapon had the wrong picture: run 9's shots, not its checks.

## What would have caught it before the run
- Run 4: `known.py` on the enum, reading every value of it.
- Run 5: the step asking for something on the weapon (it does now: `BuffAndWeapon`, step match).
- Run 8: a check that the display is shown and the row's icons are faded; that character's saved Show in, on disk.
- Run 10: a shot of the row's own icons beside the display's in run 8, compared by pixels.

## Changes made because of it
- Dev/BuffEndingTest.lua `RowOff` and `JustDisplay`: the steps hide the row themselves, and pass only with the display up and
  the row's icons faded. Replayed offline with that character's settings: the old step fails now.
- .claude/skills/test/SKILL.md, section 2, "A stand-in for a game frame proves itself first".
- Tools/engine/rules/secrets-combat.lua `forever.auracontainer.duration-text-rule`: a picture in a text goes by the font's height.
- Tools/offline/buffending.lua: real fade times, and a display that refuses to be touched in a fight.

## Cause
cause: test-bug
