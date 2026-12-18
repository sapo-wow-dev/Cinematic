# Post-mortem: Names page rework planning
Date: 2026-12-18. Runs: 20 (budget 3), 5+ wasted (runs 12 to 20 below). Ledger: Tools/tests/namestylepage.md

## Runs (from the queue's history)
  run 1 qb0a7 namestylepage  | why first | forever DONE pass=11 fail=2  WASTED (test-bug)
  run 2 q7bf2 namestylepage  | why test-bug | forever DONE pass=13 fail=0
  run 3 q73bb namestylepage  | why missed-state | forever DONE pass=21 fail=15  WASTED (test-bug)
  run 4 qc69b namestylepage  | why test-bug | forever DONE pass=33 fail=4
  run 5 qc3f1 namestylepage  | why next-build | forever DONE pass=45 fail=0
  run 6 qbe84 namestylepage  | why next-build | forever DONE pass=49 fail=1  WASTED (test-bug)
  run 7 qbc77 namestylepage  | why test-bug | forever DONE pass=49 fail=1
  run 8 qf0ec namestylepage  | why new-question | forever DONE pass=48 fail=2
  run 9 q6a40 namestylepage  | why next-build | forever STOPPED pass=17 fail=2  WASTED (stopped)
  run 10 q834f namestylepage | why test-bug | forever DONE pass=66 fail=0  WASTED (setup: the game had loaded the test before my last edit)
  run 11 q9396 namestylepage | why setup | forever DONE pass=67 fail=0 (the chip verdict ran)

## What went wrong
- Run 1 and 2: the color-bar and migration checks were written against guesses (no bar found; "inherit" values read as old keys).
- Run 3: the first collision check counted invisible row-wide hit-area buttons as text, and read a stale window scale. 15 false fails.
- Runs 1 to 5: the user's own screenshots showed names touching and on top of each other that the first test passed (it only counted names). The test looked at counts, not at geometry.
- Run 6 and 7: the scale sweep scaled the stage alone, which a player cannot do; the page's fit then left it 480 wide. The real cause (FitPreview takes its width from a 1-unit-wide parent, StylePages.lua:2985) only came out in run 8.
- Run 9: a Lua error at the chip (tonumber of a two-value return) stopped the step at 6 px, so sizes, scales, tabs, ruler and migration never ran; it also showed that StyleEditorPage's own ns.LookCStage clears fixedWidth.
- Run 10: 4 fails, 2 of them the test's (a size check that ignored the shrink, a ruler allowance too tight) and 1 real (stage 607 on first open).
- Run 11 (queued as 10 plus a chip edit): the game had loaded the test before the chip verdict was added, so that verdict never ran and a run was spent only to see it.

## What would have caught it before the run
- A geometric collision check offline or in the first run, looking at the screenshots the user later sent.
- Reading FitPreview (StylePages.lua:2980) before the first width run: the width fallback to 480 is in the code.
- Running the chip's two-value call through the offline stand-in (a check of the shrunk branch).
- Editing the test and code fully before `/reload`, then one add.

## Changes made because of it
- Dev/TestSteps.lua:349 `Steps.Collisions`: text on text, text on a control, text nearer than a gap, cut text, anything outside a frame; ignores hit-area buttons with no text or texture. Offline checks in Tools/offline/teststeps.lua (5 new).
- Dev/NameStylePageTest.lua: the stage step checks true on-screen px, 590 width at every size, the window scales (scaling SettingsPanel, not the stage), close and reopen, three columns and three cells, the chip only while shrunk, and the chip naming the second line.
- Options.lua stage:Refresh: the stage holds its own 590 width on every redraw (the page's first fit left 607).
- Ledger reevaluations before runs 7 and 10 (Tools/tests/namestylepage.md).
- All seven steps marked `proven` after run q9396; a normal run now skips them, `full` runs them before the commit.

## Cause
cause: test-bug

## Runs 12 to 18 (the scroll work, after the user's "scrolling breaks the border")
- 12 q5a0d: the held stage made the settings card 28 wider (618 vs 590, 14 out each side, 2 px from the view's edge). Cause: host:StageEdges returned the margin once the stage left its spot.
- 13 q2af6: card sides constant after the fix (9 pass). Shot showed the whole stage over the Size tab's rows.
- 14 q7e79, 15 q7676: the stage is visible on the Size tab only after a hold and drop; unscrolled it is clean. Cause: StylePages.lua Drop put the stage back on pin.home (the page, captured before the tabs adopted it onto the Look tab's frame).
- 16 q6369 (WASTED, setup): ns.OpenOptions("Name Style") opens the tab last picked; the run was on the Names Show tab and 11 card checks read the wrong page.
- 17 qbb6b: 55 pass, 0 fail. 18 qb3f6: the full run, 122 pass, 0 fail.
- What would have caught it: a scroll step in the first build (the page was only ever looked at unscrolled, so the pinned card change and the Size tab drop were never seen); a test that picks its own tab instead of trusting the last one; logging the stage's parent frame in the first run, not the ruler's.

## Changes made because of runs 12 to 18
- Style/Studio/Studio.lua host:StageEdges: outside 0-40 returns the last measured edges (self.stageL, self.stageR), not the margin, so the card keeps its width while the stage is pinned. Touches every Look C page that pins its preview.
- Style/StylePages.lua Lift/Drop: the stage goes back to the frame it left (pin.back), and that frame's OnHide/OnShow re-ask the pin, so a tab picked while it is held lets it go.
- Options.lua: ns.nameStyleTabHosts exposes the tab frames to the test.
- Dev/NameStylePageTest.lua step 8 scroll: sweeps Default, its last tab and Friendly players at 0/40/160/400/bottom; card sides constant and 6+ inside the view, rows 6+ inside the card, held band inside the view, the stage not visible on the Size tab (unscrolled, picked while held, at the top, 120 down), each with a shot; Page() picks the Style tab itself (ns.ShowHubPage).
- Not covered: other Look C pages that pin (Nameplate Style), the Position tab's own scroll, gamepad, retail.

## Runs 19 and 20 (the Size tab rework, the user: "Size by changes nothing you can see", then "build the full version")
- 19 q56c2 (full): 148 pass, 1 fail. Every Names are choice clicked; Never smaller / bigger than and Far names live under Follow zoom and One size, greyed under Exact pixels; the line says Default's 20 px under Exact; 0 collisions; errors +0, blocked +0. The fail was the test's: it set a number box's text with SetText and read the setting, but the box saves only what is typed (OnTextChanged's `typed`) or scrolled.
- 20 qdbdb (sizemode only): 29 pass, 0 fail. The wheel saves Default's Max (24 -> 25); the line measures near 20 / far 16 and says "Max size holds them (they would be 20 px)" on a made-up measure.
- Wasted: none of the two; run 19 was one test bug, found and fixed in a 29-check step run.
- What would have caught it: reading BoxLine's handlers (Options.lua:808, `self.edited` set only by typed input) before writing the check; the first queue attempt (step number 6) was refused by the queue, which works as designed.
- A gap the log showed: no nameplate was in view, so the line's near / far / held text was never produced in run 19. Found by reading the log, not by the run.

## Changes made because of runs 19 and 20
- Dev/NameStylePageTest.lua step sizemode: clicks each choice as a player does, reads what is live and greyed, the line, an audit and a shot each; the Max check uses the box's wheel script (the player's path); `proven = qdbdb`.
- Plates/PlateParts.lua ns.NameSizeNow(measure) / ns.NameSizeLine(measure): an optional measure ({ pxPer, scaleRatio }) so a test with no nameplate on screen still produces the line's numbers through the plates' own Solve; Tools/offline/namesizing.lua checks it (near, far, held, the words).
- Plates/NameRowLook.lua ns.MigrateNameExactPx(Table): Flat players keep every name's size; Tools/offline/nameexactpx.lua (90 checks, every saved table), declared as nameExactPxV1 in Tools/upgrade-declared.txt.
- Tools/offline/namesizing.lua and Dev/NameSizingPageTest.lua: their Flat expectations became Exact pixels (Size in px, no Min / Max); this is the Flat change the user asked for.
- Not covered: Retail (no Size tab), gamepad, the migration on a real saved Flat profile, a kind with its own Min or Max in game, the line with a real nameplate in view.
