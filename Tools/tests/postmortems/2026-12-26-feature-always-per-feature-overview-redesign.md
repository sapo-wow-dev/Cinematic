# Post-mortem: Feature: Always per feature + Overview redesign
Date: 2026-12-26. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/overview-page.md, Tools/tests/tint-switches.md

## Runs (from the queue's history)
  run 1 qa362 overview page pick apart lists settings eyemouse eyes | why first | answers: Q10 five lines whole and lit as saved; Q11 an area's choice saves only its own; Q12 Visions on CineMode with Roll Vision on Always; Q13 Settings, back link, Favorites line, choice by the title; Q14 demo eyes on the lists' rows | forever DONE pass=64 fail=0 skip=0
  run 2 q4594 overview page lists leftlist | why next-build | answers: Q15 Q16: do the new Interface and Camera pages look like the approved mock with real fonts and art, and does the one-line-an-area left list light, open and click right | forever DONE pass=25 fail=1 skip=0
  run 3 qf8e4 tintswitches  | why next-build | answers: Q5 all 8 switch states draw and name their own parts; Q6 the three rows on one level, each menu writing only its own settings; Q7 Color tint on Always stays alone with CineMode off, all back with it on; Q8 the Color tint page's Show in | forever DONE pass=77 fail=0 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
No run was wasted. Run 2 had one fail that was the test's own: Interface's page looked up as "HUD:hud", not "Standard Frames".

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
The test itself run offline. Run 3 did that first: it showed "Right now: None" with only the Color tint on, fixed before the game run.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
`Tools/offline/overview.lua` checks Interface's menu; `Tools/offline/tintswitcheskit.lua` (new) runs `/cine debug tintswitches` offline on both clients.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
