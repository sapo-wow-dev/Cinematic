# Post-mortem: Heal Kit addon with Heal Vision
Date: 2026-12-17. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/healkit.md

## Runs (from the queue's history)
  run 1 qfd1e healkit  | why first | answers: Does Heal Vision fade HealKitParty1 (you, solo, full health) whole, leaving its content part's own alpha alone; and does Theirs still stand aside? | forever DONE pass=44 fail=3 skip=0  WASTED (test-bug)
  run 2 q26d0 healkit  | why test-bug | answers: Does Heal Vision own HealKitParty1 by health with its content part left alone; why did the cooldown icon read 1.00 while forced hidden (q6eb1 had 0.00)? | forever DONE pass=46 fail=1 skip=0
  run 3 qfd56 healkit  | why new-question | answers: Who sets HealKit's cooldown icons to alpha 1 while our row holds them at 0 (q26d0 read 1.00 on 5 of 6; q6eb1 0.00)? | forever DONE pass=46 fail=1 skip=0
  run 4 q9689 healkit  | why new-question | answers: Q9: do the cooldown icons stay hidden (alpha 0) while HealKit sets their alpha every frame, with no let be log line | forever DONE pass=47 fail=0 skip=0

## What went wrong
- Run 1 (qfd1e, wasted): two vision verdicts read the cell's alpha, which is secret in game once Heal Vision fades it, so Plain() gave nil and they failed. A test bug, known as a trap (secret alpha) but not applied to the new step.
- Runs 2 and 3 (q26d0, qfd56): both failed on the cooldown icons. Run 2 showed the fail; run 3 was needed only because the first culprit probe (first SetAlpha write above 0.02) can catch the legit fade-out easing and named nothing. The cause was in the log of run 2 already: the line "set at more than 30 a second: let be for 5 s" at 05:32:43. I read the stack probe before grepping the log for "let be".
- Run 4 (q9689): the fix, passed.

## What would have caught it before the run
- Run 1: a rule from known.py ("secret alpha: never read GetAlpha of a faded frame in a verdict") applied to the new step; the offline stand-in reads plain alpha, so it can't show it.
- Run 3: grep the saved log for the "Fight:" lines (Conflicts.lua NoteAddonFight) before building a culprit probe; the addon's own frame being let be is the first suspect for "alpha stays 1 though the row says hidden".
- The regression itself (3043dcef, 2026-12-16): nothing pinned that HealKit's icons, set every frame by design, stay held.

## Changes made because of it
- Tools/offline/healkit.lua:111 pins that the icons' row has noBackoff and hookAlpha; Tools/offline/addonfights.lua:140-155 pins that a noBackoff row is never let be at 100 sets a second and a plain row still is. This is the check that would have caught the regression.
- Dev/HealKitSupportTest.lua (the vision step, ~line 321) now reads the rule (ns.HealVisionWhy) plus a shot, never the faded cell's alpha.
- No change to the kit-wide secret-alpha lesson: a generic check that a TestKit verdict reads GetAlpha of a Heal Vision frame would need a lint in Tools/stepslint.py; not built, one occurrence.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug (run 1), new-question (runs 2, 3)
