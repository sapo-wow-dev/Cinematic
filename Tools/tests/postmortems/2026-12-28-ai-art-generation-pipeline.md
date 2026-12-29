# Post-mortem: AI art generation pipeline
Date: 2026-12-28. Runs: 12 (budget 3), 0 wasted. Ledger: Tools/tests/themes2-page.md

## Runs (from the queue's history)
  run 1 q67ed themestwo warlock warlocktile warlockpet | why first | answers: Q44 its look, texts, fades and low bars; Q45 does it meet the pet frame, shards or buffs; Q46 its tile | forever DONE pass=10 fail=0 skip=0
  run 2 qca5d themestwo warlockpet | why next-build | answers: Q47 the violet at game size, Q48 the pet frame's metal takes it and None gives it back, Q49 a real warlock's shards and demon clear of the art | forever DONE pass=2 fail=2 skip=0
  run 3 qa2ef themestwo druid druidtile druidpet | why next-build | answers: Q50 the look and name at game size, Q51 what the antlers and leaves meet, Q52 its tile | forever DONE pass=12 fail=0 skip=0
  run 4 qf625 themestwo paladinpet paladin paladintile | why next-build | answers: Q53 as the picture, name and fades; Q54 pet frame and buffs clear; Q55 swords at the screen's top; Q56 its tile | forever DONE pass=12 fail=0 skip=0
  run 5 q6311 themestwo magepet mage magetile | why next-build | answers: Q57 as the picture, name, numbers and fades; Q58 pet frame and buffs clear; Q59 the crystal at the screen's top; Q60 its tile | forever DONE pass=12 fail=0 skip=0
  run 6 q9e42 themestwo hunterpet hunter huntertile | why next-build | answers: Q61 as the picture, name, pointed health bar and shorter power bar; Q62 pet frame and buffs clear; Q63 whole at the Classic layout's spot; Q64 its tile | forever DONE pass=12 fail=0 skip=0
  run 7 q9c94 themestwo priestpet warrior warriortile shaman shamantile rogue roguetile priest priesttile | why next-build | answers: Q65 to Q68: each as the approved picture with its name readable, the Priest's spear against the pet frame, what the Classic layout cuts, their tiles | forever DONE pass=36 fail=0 skip=0
  run 8 q07b1 themestwo paladinpet magepet priestpet paladin paladintile mage magetile priest priesttile | why next-build | answers: Q69 to Q72: each as the approved picture with its name readable, their cloth and tassels against the pet frame and buffs, what the Classic layout cuts, their tiles | forever DONE pass=36 fail=0 skip=0
  run 9 qcf6c themestwo druidpet hunterpet priestpet shamanpet roguepet evokerpet monkpet druid druidtile hunter huntertile shaman shamantile rogue roguetile priest priesttile evoker evokertile monk monktile | why next-build | answers: Q73 to Q76: each as the approved picture with its name readable and your face clear, what hangs under them against the pet frame and buffs, what the Classic layout cuts, their tiles | forever DONE pass=84 fail=0 skip=0
  run 10 qb5f2 themestwo warlockpet warriorpet deathknightpet demonhunterpet warrior warriortile warlock warlocktile druid druidtile paladin paladintile mage magetile hunter huntertile rogue roguetile monk monktile deathknight deathknighttile demonhunter demonhuntertile | why next-build | answers: Q77 to Q80: each as the approved picture with the name on its new panel and the Death Knight's face whole, what hangs under the four new ones against the pet frame and buffs, what the Classic layout cuts, their tiles | forever DONE pass=96 fail=0 skip=0
  run 11 q3351 themestwo evokertile names | why next-build | answers: Q81 the name in the middle of each panel and what still gets cut; Q82 the tiles with the new name place | forever DONE pass=57 fail=0 skip=0
  run 12 q473b themestwo demonhunterpet warlock warlocktile rogue roguetile demonhunter demonhuntertile names | why next-build | answers: Q83 the long name whole on all three; Q84 each as the approved picture; Q85 the second blade clear of buffs and the pet frame; Q86 their tiles | forever DONE pass=43 fail=0 skip=0
  run 13 q6dc3 themestwo warriorfire warriortile | why next-build | answers: Q87 to Q91, the Warrior's moving fire | forever DONE pass=12 fail=0 skip=0
  run 14 qe64e themestwo warriorfire | why test-bug | answers: Q87 the pictures turn, Q88 round sparks | forever DONE pass=7 fail=0 skip=0
  run 15 qa4bc themestwo warriorfire deathknightfrost deathknighttile | why next-build | answers: Q92 to Q96, the Death Knight's moving frost | forever DONE pass=19 fail=0 skip=0
  run 16 q2646 themestwo roguepoison roguetile deathknightfrost | why next-build | answers: Q97 to Q101, the Rogue's dripping poison | forever DONE pass=20 fail=0 skip=0
  run 17 q4aa7 themestwo hunterwind huntertile | why next-build | answers: Q102 to Q106, the Hunter's wind | forever DONE pass=16 fail=0 skip=0
  run 18 qb762 themestwo hunterwind huntertile | why next-build | answers: Q103, the arrow on its ring | forever DONE pass=16 fail=0 skip=0

## What went wrong
Nothing was wasted in the queue's sense: seven classes' art plus one color change, each picture approved by the user first.
Run 2 had 2 FAILs of the test's own (it read a tint's color, secret once CineMode has faded the texture). Runs 3 to 6 were one
class each, about 12 checks a run; run 7 took four classes and 36 checks for the same clicks from the user (Edit Mode open and shut).
Runs 8 to 12 (2026-12-28): the classes redrawn, then again for the name's room. Runs 11 and 12 were for the name alone: the room a
long name needs was measured in game only after the art was approved.
Run 14 repeated run 13's fire: the shots came 1.65 s apart, the loop is 1.6 s, so all five showed one picture; and a 16 px spark drawn at 3 px broke up.
Run 19 passed 50 checks but its held shots were all taken at the round's start: a guard for the offline clock, which stood still, ended every wait at once.
Run 20 caught every moment, but its limit of 0.03 s was shorter than a frame: 7 FAILs with nothing wrong.

## What would have caught it before the run
Run 2's FAILs: known.py on GetVertexColor and secret alpha. Runs 3 to 6: asking for the remaining designs together, as was done
before run 7; what each picture meets was already measurable from its own pixels against the places in older logs.
Runs 11 and 12: a name panel of at least 86 points (about 450 px of the 1248 px picture) asked for in the first prompt.

## Changes made because of it
- Media/make_class_art.py:47: one art script takes several classes, so a batch of pictures costs no more to wire than one.
- Dev/ThemesTwoTest.lua:354: the pet frame step reads both layers and passes art that lies behind the pet frame, so a harmless
  overlap doesn't cost a run or a change to approved art.
- Dev/ThemesTwoTest.lua, BesidePet's Worn: gray or not decides once the color is secret (after run 2; rule forever.alpha.secret-sticks).
- Dev/ThemesTwoWarrior.lua:28: a long name steps down to size 8.5 by itself, so 86 points is enough for any class.
- Dev/ThemesTwoTest.lua:287: the names step fails when a 19 letter name is cut, so a new frame's panel is judged by a number.
- Dev/ThemesTwoTest.lua, Fire: each shot of a loop waits a quarter loop more and logs the loop's place, so equal shots can't pass for moving ones.
- Media/make_warrior_fire.py: a piece drawn at 3 px is made at 4 px.
- Tools/engine/rules/ui-frames.lua, forever.animation.origin-offset-far: an animation's origin takes no offset in points (run 17: the Hunter's arrow flew off); a picture is made with its turning point in its middle.
- Tools/offline/themestwo.lua: the <class>moves steps run with a clock that moves, and fail when a moment is held early; the step itself has a verdict on the time (run 19).
- Dev/ThemesTwoTest.lua, PiecesMove: a moment is right when it is the first frame past it, whatever the frame rate (run 20).

## Cause
cause: other (one approved picture at a time), test-bug (run 2), missed-state (runs 11, 12), test-bug (runs 13, 19, 20)
