# Post-mortem: TextStatusBar tainted value error
Date: 2026-12-21. Runs: 5 (budget 3), 3 wasted. Ledger: Tools/tests/character-key-taint.md, Tools/tests/game-window-open-taint.md

## Runs (from the queue's history)
  run 1 q0ea6 bartaint charscan charsettings chartalents chargamemenu charkey | why first | answers: Q1 Q2 Q3 Q4 in Tools/tests/character-key-taint.md | forever DONE pass=7 fail=0 skip=0  WASTED (setup)
  run 2 qc397 bartaint charqol chartalcalc charkey2 chartoggle | why setup | answers: Q1-Q4 with the features on; Q5 the control (Tools/tests/character-key-taint.md) | forever DONE pass=5 fail=2 skip=1  WASTED (setup)
  run 3 q4ce5 bartaint charload charqol chartalcalc charkey2 chartoggle | why setup | answers: Q4 with the features on, Q2 via the Talent calculator, and which of run 2's 4 errors were the open, the close and the key | forever DONE pass=8 fail=0 skip=0
  run 4 q1e62 bartaint charload winscan winother winkey | why new-question | answers: Q1-Q5 of Tools/tests/game-window-open-taint.md: do the restore's other windows, Inspect and the bags leave shared roots ours or error, and does the player's own character key error after them | forever DONE pass=19 fail=0 skip=0  WASTED (test-bug)
  run 5 q055d bartaint charload winwhy | why test-bug | answers: Q1 and Q5 of Tools/tests/game-window-open-taint.md for FriendsFrame, EncounterJournal and PVEFrame: why they did not show, and whether they taint once open | forever DONE pass=0 fail=0 skip=0

## What went wrong
- Run 1 (q0ea6): the Quality of Life page is off by default in every profile, so talentLink, talentCalc, reloadKeepWindows and dragPanels read false and none of their code ran; the steps called ShowUIPanel directly and tested nothing of ours.
- Run 2 (qc397): the QoL module itself was not loaded (loadQoL off), so the features did not exist, and my control step counted its own expected tainted fields as a FAIL (a verdict bug).
- Run 4 (q1e62): the run answered its questions, but three windows (Friends, Encounter Journal, Group Finder) said only "did not show", with no reason, which cost run 5 (q055d).
- Run 3 (q4ce5) and the fix itself were right: the stack of the player's error was reproduced by ToggleCharacter from our code (the reload restore).

## What would have caught it before the run
- Runs 1 and 2: reading the module gate (Core.lua:2062 handleQuality default off, Modules.lua:425 loadQoL off for new installs) and the saved test profile before queueing; the preflight rule already says to check the setup on disk, I did not do it for the module.
- Run 5: the game's own export. Camelot/FriendsFrame.lua:1264 shows ToggleFriendsFrame opens the Social UI, and EncounterJournal / PVEFrame are not in Forever's export: reading it first would have told me those three windows are not Forever's, with no run.
- The known-errors rule named one function (ToggleCharacter), and Reload.lua sat on its allow list with no test behind it since 2026-12-16.

## Changes made because of it
- Dev/BarTaintTest.lua:157 WinRun logs why a window did not show (frame type, addon, a raised error) and tries a direct open, so a window that does not open explains itself in the same run.
- Dev/BarTaintTest.lua:614, :636, :653: the new steps abort with "Quality of Life not loaded (charload first)" when the entry point is nil, instead of testing nothing; charload (:486) loads the module with one Reload.
- Tools/errors/known.lua:155 (game-window-open-from-our-code): a check over every game-window open from our code, an allow list where each file needs the run that showed it clean; an unlisted file or a new window fails the pre-commit hook.
- .claude/skills/support/SKILL.md step 4b (Setup): modules and pages that are off by default must be turned on and loaded by the test, and the step aborts when their entry point is nil.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: setup
