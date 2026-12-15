# Post-mortem: Name size glitch investigation
Date: 2026-12-15. Runs: 11 (budget 3), 3 wasted. Ledger: Tools/tests/name-reshow.md

## Runs (from the queue's history)
  run 1 q0e03 namereshow  | why first | answers: Q1 does a name come back at a wrong size on its first frame (and which of scaleRatio, pxPer, size, plate scale is off then)? Q2 do the re-show reset and 0.3 s hold remove it? | forever DONE pass=0 fail=1 skip=0
  run 2 q8c5c namereshow  | why new-question | answers: Q3 which part of the scale chain (text scale, ignoring flag, UnitFrame, plate) is off on the first frames? Q4 does ns.plateNameNoCounter remove the spikes (is the counter the cause)? Q5 what Apply saw and did on each frame | forever DONE pass=1 fail=0 skip=2  WASTED (setup)
  run 3 q9600 namereshow  | why setup | answers: Q3 which part of the scale chain (text scale, ignoring flag, UnitFrame, plate) is off on the first frames? Q4 does ns.plateNameNoCounter remove the spikes (is the counter the cause)? Q5 what Apply saw and did on each frame | forever DONE pass=2 fail=0 skip=1
  run 4 q3b87 namereshow  | why new-question | answers: Q5 does a plate re-created spike where a name re-shown does not? Q3 which scale-chain link is off when it does | forever DONE pass=1 fail=2 skip=1
  run 5 q878c namereshow 2 | why new-question | answers: Q6 targeting draws the name's first frame big and low; Q7 plate scale on that frame | forever DONE pass=1 fail=1 skip=1  WASTED (test-bug)
  run 6 q2452 namereshow 2 | why test-bug | answers: Q6 targeting draws the name's first frame big and low; Q7 plate scale on that frame | forever DONE pass=0 fail=1 skip=0
  run 7 q5911 namereshow 2 | why new-question | answers: Q6 hostile targets draw the first frame big/low; Q7 plate scale on that frame; where the name sits (place read fixed) | forever DONE pass=0 fail=0 skip=1  WASTED (all-skip)
  run 8 qc29b namereshow 2 | why test-bug | answers: Q8 which name (game's or ours) draws the big/low first frame on a hostile target; Q6/Q7 with the right object watched | forever DONE pass=1 fail=1 skip=0
  run 9 q0332 namereshow 2 | why next-build | answers: the fix removes the 1.5x first frame on a target (0 of 8 seen spikes; qc29b had 7 of 8); the held frame costs at most 3 frames of delay | forever DONE pass=1 fail=1 skip=0
  run 10 qcef1 namereshow 2 | why new-question | answers: does the 1.56x-off-px state on the first target's fade-in last, end, or stay unseen (alpha, frames); what the chain reads | forever DONE pass=1 fail=2 skip=0
  run 11 q9d66 namereshow 2 | why new-question | answers: stale font or wrong held px on the first target (font size vs size x pxBase); what the target plate's apply/own-name calls were | forever DONE pass=3 fail=0 skip=0

## What went wrong
- run 2 q8c5c (setup): one plate up and its name never showing, nothing recorded: the step did not wait for names on screen.
- run 5 q878c (test-bug): the target step called TargetUnit / ClearTarget from a step's timer: 19 ADDON_ACTION_FORBIDDEN, nothing targeted, the recorded shows were the setup's. The game takes targeting only from a player.
- run 7 q5911 (all-skip): hostile target with its bar up never shows OUR text (ApplyPlate's nameOnly), the recorder watched only ours; the game's own name was the one on screen.
- run 8 qc29b (test-bug, partly): found the 1.56x first frame (7 of 8) but the new both-names recorder read alpha with GetEffectiveAlpha, which a FontString lacks, so it judged nothing; the place read (GetBottom) was nil on every row, all four fallbacks too.
- runs 9-11: the fix (held at alpha 0 until the scale reads right), its check, and an intermittent fade-in state (drawn 15.6 against 10 held) seen in 4 runs, not in run 11.

## What would have caught it before the run
- run 5: a preflight scan of the test's Lua for protected calls (done, below). The engine rule forever.enemyfocus.clear-snaps already said "clearing a target is protected".
- run 7: reading ApplyPlate (PlateParts.lua) before building the recorder: our text exists only while the plate is name-only. 20 minutes of reading, one run saved.
- run 8: an offline check that a recorder's every read exists on the object it is called on (FontString has GetAlpha, not GetEffectiveAlpha); the offline judge used fake objects with every method, so it could not see it.

## Changes made because of it
- Tools/testqueue.py: protected_calls / protected_problem (PROTECTED_CALLS, TargetUnit, ClearTarget, FocusUnit, AssistUnit, CastSpellByName, UseAction, UseItemByName, SendChatMessage, ...) refuse an `add` for a kit test whose Dev file calls one outside r:Click (a line marked `-- protected-ok` is let through); selftest covers it; 0 existing Dev tests flagged. Would have stopped run 5.
- Plates/PlateParts.lua: ns.plateNameSettle + the hold in OwnName (the product fix), with Tools/offline/namereshowjudge.lua's checks of its release rule.
- Not changed, would need: an offline stand-in whose fake FontStrings only have the methods the game's do (a method list per widget type), so a recorder reading a method the widget lacks fails offline; and a rule note for the engine rules file: "a hidden text's effective scale reads 1.0 for its first shown frame" (forever.fontstring.scale-first-frame), added when run 9's pass is in a full run.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug (runs 5 and 8 wasted by the test itself; run 7 watched the wrong object)
