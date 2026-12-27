# Post-mortem: Rain background image
Date: 2026-12-26. Runs: 5 (budget 3), 2 wasted. Ledger: Tools/tests/visualspages.md

## Runs (from the queue's history)
  run 1 qf824 visualspages weatherdemo putback | why first | answers: Q11 drawn rain, snow and sand show inside the picture and Throne of Thunder is whole; Q12 each weather button plays with every effect off, ends by itself, and a changed setting stops it; Q13 what a frame of a demo costs | forever DONE pass=13 fail=0 skip=0
  run 2 q5c53 visualspages update views controls weatherrows putback | why next-build | answers: Q14 the three rows open, play, start at 50% and fit; Q16 your own save came through the update | forever DONE pass=42 fail=4 skip=0
  run 3 qfd23 atmosphere weatherpage stylepage weather viewdist colors weatherfx | why next-build | answers: Q15 frost only in snow, lens only in rain, scaled by how heavy it is; density held and put back | forever DONE pass=22 fail=4 skip=0  WASTED (test-bug)
  run 4 q831b atmosphere stylepage colors weatherfx | why test-bug | answers: Q15 frost and rain on the lens gone in clear skies, with Fade in at 1 second | forever DONE pass=22 fail=0 skip=0  WASTED (test-bug)
  run 5 q71ee visualspages controls putback | why test-bug | answers: Letterbox's Shape, Line and Come in each change their setting | forever DONE pass=11 fail=0 skip=0

## What went wrong
Runs 2 and 3: 8 fails, none the addon's. Four on Letterbox: the test told the picked choice by its gold words, gray since
3ead0848. Three on fades: the colors step left the old Weather Style switch off, so weatherfx faded over 8 seconds, not the 1
it set. One: Fade in was checked below the window's edge. Runs 4 and 5 were only to see those fixed.

## What would have caught it before the run
The offline rehearsal (effectpages.lua forever kit) showed the four Letterbox fails. They were taken as the lab's because HEAD had them too.
Its fifth fail, Style General, was stale too: the preview is on Your themes since 582e050f.

## Changes made because of it
- Dev/VisualsPagesTest.lua: controls finds the choice not picked by its gray words; scenes looks at Your themes. The rehearsal is at 0 fail (87 pass), so a new fail stands out.
- Dev/AtmosphereTest.lua: colors puts weatherStyle back on; weatherfx sets it itself and checks Fade in is the 1 second set; stylepage checks Fade in with the rows closed.
- .claude/skills/test/SKILL.md, section 4: a rehearsal fail is never "only offline".

## Cause
cause: test-bug
