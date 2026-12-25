# Post-mortem: Heal vision redesign
Date: 2026-12-25. Runs: 9 (budget 3), Forever's half of the last one waiting. Ledger: Tools/tests/heal-vision-menu.md

## Runs (from the queue's history)
  run 1 qfa2d healglow  | why first | answers: Q2 glow pulses and shows with its frame faded; Q3 usePredicted counts casts; Q4 heal calculator clamped at the line; Q5 secret bool and secret alpha together; Q6 UNIT_HEAL_PREDICTION for your cast; Q7 cost; Q8 glow on real member frames if grouped | forever DONE pass=9 fail=0 skip=1
  run 2 q54d8 hvpreview  | why next-build | answers: Q11 the built page looks and works as the mock | forever DONE pass=54 fail=10 skip=0
  run 3 q3ec0 healglow glow heal members | why next-build | answers: Q2 the glow is dark above its line; Q4 a heal that doesn't fill you; Q8 the glow on real member frames in a fight; Q12 the alpha made from two secrets | forever DONE pass=10 fail=0 skip=2
  run 4 q5fc4 hvpreview page views clicks plates | why next-build | answers: Q11 the page's own controls work when clicked, out of CineMode | forever DONE pass=44 fail=0 skip=0

## What went wrong
- Run 1: the group step waited for a group that was already up (the kit waits for a check to go false first) and hung.
- Run 2: every control of the new page greyed: it asked ns.Setting, off out of CineMode, not ns.PageSetting.
- Run 3: the heal and group steps skipped: queued for a healer in a group, met a mage alone.
- Run 7 (q7cae): "6 glows up" counted shown frames, lit or not, so the tank's missing glow passed; the shots showed it.
- Run 9 (q1d84): a line at 90% nobody fell under; Forever skipped, a druid alone.

## What would have caught it before the run
- Run 2: the offline page test with the feature held to CineMode, as it is on a new install.
- Run 3: queueing the steps that need a healer in a group apart, only when the user has one.
- Run 7: reading our health call next to the game's bar's (predicted against not) shows the late answer.

## Changes made because of it
- Tools/offline/pagesettinglint.lua (new): a settings page reading a CineMode-held switch with ns.Setting fails.
- Tools/offline/healpage.lua: runs with Heal Vision held to CineMode and CineMode off; fails on the old line.
- Dev/HealPlatesTest.lua, members: no ask when the group is up; sets outsideCineHeal, and stops if Heal Vision isn't running.
- Dev/HealPlatesTest.lua, step track: a shot a second read against the game's own bars; waits for a group.
- Tools/engine/rules/secrets-combat.lua, retail.unithealthpercent.unpredicted-late; Tools/offline/healglow.lua: a late
  unpredicted health, and no such read left in the Vision.

## Cause

cause: missed-state
