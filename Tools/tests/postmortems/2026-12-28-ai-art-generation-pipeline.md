# Post-mortem: AI art generation pipeline
Date: 2026-12-28. Runs: 7 (budget 3), 0 wasted. Ledger: Tools/tests/themes2-page.md

## Runs (from the queue's history)
  run 1 q67ed themestwo warlock warlocktile warlockpet | why first | answers: Q44 its look, texts, fades and low bars; Q45 does it meet the pet frame, shards or buffs; Q46 its tile | forever DONE pass=10 fail=0 skip=0
  run 2 qca5d themestwo warlockpet | why next-build | answers: Q47 the violet at game size, Q48 the pet frame's metal takes it and None gives it back, Q49 a real warlock's shards and demon clear of the art | forever DONE pass=2 fail=2 skip=0
  run 3 qa2ef themestwo druid druidtile druidpet | why next-build | answers: Q50 the look and name at game size, Q51 what the antlers and leaves meet, Q52 its tile | forever DONE pass=12 fail=0 skip=0
  run 4 qf625 themestwo paladinpet paladin paladintile | why next-build | answers: Q53 as the picture, name and fades; Q54 pet frame and buffs clear; Q55 swords at the screen's top; Q56 its tile | forever DONE pass=12 fail=0 skip=0
  run 5 q6311 themestwo magepet mage magetile | why next-build | answers: Q57 as the picture, name, numbers and fades; Q58 pet frame and buffs clear; Q59 the crystal at the screen's top; Q60 its tile | forever DONE pass=12 fail=0 skip=0
  run 6 q9e42 themestwo hunterpet hunter huntertile | why next-build | answers: Q61 as the picture, name, pointed health bar and shorter power bar; Q62 pet frame and buffs clear; Q63 whole at the Classic layout's spot; Q64 its tile | forever DONE pass=12 fail=0 skip=0
  run 7 q9c94 themestwo priestpet warrior warriortile shaman shamantile rogue roguetile priest priesttile | why next-build | answers: Q65 to Q68: each as the approved picture with its name readable, the Priest's spear against the pet frame, what the Classic layout cuts, their tiles | forever DONE pass=36 fail=0 skip=0

## What went wrong
Nothing was wasted in the queue's sense: seven classes' art plus one color change, each picture approved by the user first.
Run 2 had 2 FAILs of the test's own (it read a tint's color, secret once CineMode has faded the texture). Runs 3 to 6 were one
class each, about 12 checks a run; run 7 took four classes and 36 checks for the same clicks from the user (Edit Mode open and shut).

## What would have caught it before the run
Run 2's FAILs: known.py on GetVertexColor and secret alpha. Runs 3 to 6: asking for the remaining designs together, as was done
before run 7; what each picture meets was already measurable from its own pixels against the places in older logs.

## Changes made because of it
- Media/make_class_art.py:47: one art script takes several classes, so a batch of pictures costs no more to wire than one.
- Dev/ThemesTwoTest.lua:354: the pet frame step reads both layers and passes art that lies behind the pet frame, so a harmless
  overlap doesn't cost a run or a change to approved art.
- Dev/ThemesTwoTest.lua, BesidePet's Worn: gray or not decides once the color is secret (after run 2; rule forever.alpha.secret-sticks).

## Cause
cause: other (one approved picture at a time), test-bug (run 2)
