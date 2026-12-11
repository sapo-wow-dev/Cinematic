# Post-mortem: Blizzard nameplate options integration
Date: 2026-12-11. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/plate-game-holds.md

## Runs (from the queue's history)
  run 1 q43fd plategameholds  | why first | answers: Q1 SetCVarBitfield sends CVAR_UPDATE?; Q2 a logout give-back is saved?; Q3 the game rewrites them at login?; Q4 Forever's style menu read, 4 styles?; Q5 the game's row names; Q6 rows drawn on Default, Quick, Auras, Cast Bars, Layout, Smart | forever DONE pass=59 fail=3 skip=0
  run 2 qa68c plategameholds  | why next-build | answers: Q6 rows on Cast Bars, Layout and Smart drawn, inside, over nothing | forever DONE pass=51 fail=0 skip=0
  run 3 q2a48 plategameholds  | why new-question | answers: Q7: the preview (the game's plate copy) shows each game setting as picked and goes back when let go | forever DONE pass=23 fail=0 skip=0  WASTED (test-bug)
  run 4 q94c4 plategameholds  | why test-bug | answers: Q9: does the preview show Debuff Padding (the gap over the name); what each change looks like (shots) | forever DONE pass=23 fail=0 skip=0

## What went wrong
- Run 3 (q2a48): the new preview step gated its screenshots on `r:Proven("plategameholds preview shots")`, a label that named no run. Outside a full run Proven said yes, so no shot was taken. Its Debuff Padding check read the debuff row's first anchor point (LEFT, offset 1 -> 0) instead of the gap you see, and passed by accident. Run 4 was needed to see padding (BOTTOM over the name: 0.91 -> 30.08) and the shots.
- Run 5 (qf90d): the Huge fit worked (its shots), but the new step's label check compared left-right only, and failed the guides' own placement over the line's top. The kit's r:Overlaps compares both ways; a hand-made 'clear of' check should too.
- Run 1's 3 fails were the test's too (the Smart rows measured against a 1x1 holder), but run 2 was due anyway for the renamed rows.

## What would have caught it before the run
- The kit refusing a proof that names no run (now done, below): the shots would have been taken in run 3.
- Reading the game's UpdateAnchors before writing the read: the debuff row has two points (LEFT and BOTTOM), and only BOTTOM carries the padding. A check should read what you see (the gap), not one anchor's number.

## Changes made because of it
- Dev/TestKit.lua Run:Proven: a proof whose text names no run ("run N", "runs N", a queue id) is checked anyway, and the log says "not proven, no run named in it, checked". Pinned in Tools/offline/testkit.lua ("proven: a proof naming no run is checked", "proven: a queue id is a run named"), both clients.
- Dev/PlateMatchTest.lua:711: the one existing proof with no run named now names its runs (run 10 and the full run, its ledger), so it behaves as before.
- Dev/StyleStudioTest.lua plategameholds step 6: padding read as the gap between the row's bottom and the name's top, every anchor logged; shots taken every run.

- Dev/StyleStudioTest.lua plategameholds step 7: the label is clear when it's left of, above or below the bar (both ways), not left of it only.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
