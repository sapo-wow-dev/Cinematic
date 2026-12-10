# Post-mortem: Fix stylelinks test: 41 failing link checks
Date: 2026-12-10. Runs: 4 (budget 3), 0 wasted. Ledger: Tools/tests/style-links-gamepad.md

## Runs (from the queue's history)
  run 1 q225b stylelinks back offcard forward none | why first | answers: #1: with the gamepad UI on, does each Style gear's click land on its settings page and each settings page show its palette (ns.PageOnScreen)? If not, which window line and pages are up instead (ScreenNow on every FAIL)? | forever DONE pass=40 fail=41 skip=0
  run 2 qab3d stylelinks openprobe | why new-question | answers: #2: q225b's links left the window on Cinematic with the gamepad UI on: does OpenToCategory fire and find the line, does something select Cinematic again after it, and does opening next frame or after shutting the window land? | forever DONE pass=1 fail=0 skip=0
  run 3 q1b74 stylelinks openprobe | why new-question | answers: #3: qab3d showed SelectCategory(page) runs yet the line reads Cinematic after: which call sets Cinematic back (the gamepad's OnSmartNavSelect through OnCategorySelected, or another), so the fix knows what to avoid? | forever DONE pass=1 fail=0 skip=0
  run 4 qfd49 stylelinks back offcard forward taint none | why next-build | answers: #4: with the line click after the bounce, do all link checks land on Forever with the gamepad UI on, and does the left list gain no tainted field? | forever DONE pass=103 fail=6 skip=0

## What went wrong
- Run 3 (q1b74) was avoidable: run 2's hook on SettingsPanel.SelectCategory missed the second pick because the game's
  list calls a callback captured at load; hooking the list's SetCurrentCategory with debugstack in run 2 would have named
  the bounce at once.
- Run 4 (qfd49) logged "its open landed" for every link while the repair had in fact fired: one field (ns.lastLinePick)
  written by both opens of a link, the second over the first. The saved deverror stack showed the truth.

## What would have caught it before the run
- Reading Blizzard_CategoryList.lua's OnSelectionChanged (SmartNavigation:SelectButton on every select) before run 4
  would have said a line click from our code meets EnsureIsSecure: blocked lines, as the known entry
  settings-open-focus-line already records for EnterFocusGroup.

## Changes made because of it
- Dev/StyleLinksTest.lua openprobe: hooks the list's SetCurrentCategory with the caller's stack (every pick, captured
  callbacks too), and every FAIL logs ScreenNow (window, picked line, pages up): commits 5f5676e6, 51dcd5af.
- Dev/StyleLinksTest.lua taint step: the left list's tainted fields before and after four links (54050c39).
- Tools/engine/rules/ui-frames.lua forever.gamepad.opentocategory-bounces-back (51dcd5af); its qfd49 line (the line
  click: blocked + taint) waits on the user's OK for the commit-msg guard.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: game-fact
