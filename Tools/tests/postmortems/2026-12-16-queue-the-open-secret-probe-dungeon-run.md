# Post-mortem: Queue the open secret probe dungeon run
Date: 2026-12-16. Runs: 6 (budget 3), 3 wasted. Ledger: Tools/tests/privateauras.md, Tools/tests/secret-probe.md

## Runs (from the queue's history)
  run 1 q2e1c secretprobe 1 3 | why new-question | answers: Q3 friendly plate tooltip + chat tab tooltip, Q4 bubbles, Q5 loot names, UNIT_LEVEL (Q1); dungeon only | forever DONE pass=2 fail=0 skip=0
  run 2 qcf91 privateauras  | why new-question | answers: whose the Blizzard_PrivateAurasUI errors are: as is, every other addon off, Cinematic's parts off (known error privateaurasui-container-not-initialized) | forever CUT-OFF  WASTED (cut-off)
  run 3 qb008 privateauras  | why test-bug | answers: whose the Blizzard_PrivateAurasUI errors are: as is, every other addon off, Cinematic's parts off | forever DONE pass=3 fail=0 skip=0
  run 4 qa16d privateauras 8 9 10 11 | why new-question | answers: Q3: do Frames.lua's raid aura CVar switches cause the PrivateAurasUI errors (a fight with them on vs held off) | forever DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 5 q924f privateauras 8 9 10 11 | why test-bug | answers: Q3: do Frames.lua's raid aura CVar switches cause the PrivateAurasUI errors (a fight in a real party, switching on vs held off) | forever DONE pass=0 fail=0 skip=3  WASTED (all-skip)
  run 6 qe86c privateauras 8 9 10 11 | why test-bug | answers: Q3: do Frames.lua's raid aura CVar switches cause the PrivateAurasUI errors (errors with the switching on vs held off, and whether it took hold alone) | forever DONE pass=2 fail=0 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- Run 2 (qcf91, cut off): I queued the test while the user was in a fight. The kit's Reload button is a secure button that cannot be made in a fight, so the box had none; the user typed /reload and the run did not resume.
- Run 4 (qa16d, void): steps 8-11 were queued without step 1, where the group requirement lived. The log read group 0, the raid aura switching (group only) never happened, and the two 0-error passes proved nothing.
- Run 5 (q924f, all skipped): my fix for run 4 asked for a party; the user plays alone in the dungeon, so every step was skipped. I assumed the user had a group instead of asking where they play; the earlier runs showed group 5 and 0 on different days.
- Runs 3 and 6 ran clean but did not reproduce the errors, so the question (what triggers the Blizzard_PrivateAurasUI errors) is still open.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- Run 2: the box's button list is in the log; reading the kit for InCombatLockdown in SecureButton (Dev/TestKit.lua:946) before queueing would have shown a fight blocks the Reload button.
- Run 4: a preflight of the queued steps' own needs (a step that depends on a state set in an unqueued step).
- Run 5: asking the user where they play (alone or grouped) before building a requirement on it, and the game's own error reports (Forever/Errors/*.txt) read first: they named the load-time cause before any run.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Dev/PrivateAurasTest.lua:115 Reload helper waits for out of a fight before every Reload (offline replay Tools/offline/privateauras.lua pins it).
- Dev/PrivateAurasTest.lua:90 and :99 each fight pass logs how often the raid aura sets took hold and whether the player was in a group, so a pass where the switching cannot happen says so instead of passing as 0 errors; :187 an earlier run's numbers are cleared at step 8.
- Tools/errors/known.lua entry privateaurasui-container-not-initialized: the root from the game's own error reports (open, cause of the anchor having no parent still not known).
- Not changed (no way found): the testqueue add check for "a step depends on an unqueued step's state"; it would need each test to declare what its steps assume.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
