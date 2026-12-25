# Post-mortem: Feature: friendly NPC plates only when near
Date: 2026-12-25. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/plate-distance.md

## Runs (from the queue's history)
  run 1 q0075 farnames  | why first | answers: What our friendly NPC names do by ring (<10, 10-28, >28 yd) and whether the game shows names past plate range (shot) | forever DONE pass=3 fail=1 skip=0
  run 2 q38a9 platerings items render itemfight | why next-build | answers: Q16-Q22 (plate-distance.md): which yards can be measured on mobs', friendly NPCs' and players' plates, in fights too, how far out plates really draw, cost | forever DONE pass=5 fail=0 skip=0
  run 3 qc10b platerange ladder | why new-question | answers: Q23 plate fades in crossing 15 yd; Q24 which steps answer on enemy plates; Q25 both render settings; the three new rows as drawn | forever DONE pass=7 fail=0 skip=0
  run 4 q55c4 platerange ladder | why missed-state | answers: Q27 does 20 differ from 30 now; Q24 every enemy step's item loads; Q26 the same on retail; the Enemies in label whole | forever DONE pass=10 fail=0 skip=0; retail DONE pass=10 fail=0 skip=0

## What went wrong
Run 3 (Forever) had to be repeated: it passed 7 of 7 while its log held a cut label ("Enemies...") and a 20 yd step
that answered as 30. Both were logged with no verdict. The retail half of run 4 was needed anyway.

## What would have caught it before the run
The 20 yd step: an offline case where an item's data never comes (the stand-in always had it). The label: nothing
offline, the Menu Lab's font measured it as fitting.

## Changes made because of it
- Dev/PlateRangeTest.lua:439: a verdict that every step has its own item, and one on the label (was a log line).
- Tools/offline/platewithin.lua:112: an item's data lost three times, then late.

## Cause

cause: missed-state
