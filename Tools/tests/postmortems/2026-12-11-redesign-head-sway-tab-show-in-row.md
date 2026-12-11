# Post-mortem: Redesign Head sway tab + Show in row
Date: 2026-12-11. Runs: 3 (budget 3), 0 wasted. Ledger: (none)

## Runs (from the queue's history)
  run 1 q24dd headsway backsetup backon | why first | answers: Q7: once loaded on and set to 0 live, does writing the loaded value back live turn head sway on again (needed for a Show in row)? | forever DONE pass=1 fail=0 skip=0
  run 2 qf26b headsway tab | why next-build | answers: Does the rebuilt Head sway tab show every control, reload line, button and the three headers with no overlaps in game (shot to review)? | forever DONE pass=3 fail=0 skip=0
  run 3 q2edf headsway tab | why next-build | answers: With the box gone, does the tab's right-click path turn head sway on in game, the reload line follow it, and the tab show no box and no overlaps (shot)? | forever DONE pass=7 fail=0 skip=0

## What went wrong
- No run was wasted: each passed and answered its question. Run 3 was avoidable:
  the redesign in run 2 kept the "Head sway" box on the tab although the tab's
  own switch (right-click) already turned the same thing on and off. The user
  spotted the two switches from run 2's look, so the build had to change and
  be shown again.
- Cause of the miss: when the user picked "no Show in row", the box that was
  meant to become the row's box was left as a plain tick instead of rethought
  against the tab's switch (memory tab-is-container: a tab is its own switch).

## What would have caught it before the run
- Asking, while planning the tab, "does this tab already have a switch for
  this?" against tab-is-container. Offline: a check that a tab's first control
  isn't a box doing the tab switch's job (same name as the tab, gating every
  other setting on it).

## Changes made because of it
- Tools/offline/headsway.lua:116 and Dev/ShoulderCamTest.lua:12297: no Head
  sway box on the tab; Tools/offline/headsway.lua:85: an old saved box alone
  turns nothing on; the tab's right-click path (ns.FlipSettingKey) checked in
  both, so the tab's switch is pinned as the only on/off.
- Not made, what it would need: a general Menu Lab / sweep finding for "a box
  named as its tab that every other control on the tab greys under" (a second
  switch for the tab). It needs menu_dump.lua to record each control's GreyUnless
  owner; left for a /test-retro to weigh.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: other (a design miss found from the shot, not a test fault)
