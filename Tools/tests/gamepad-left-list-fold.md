# Gamepad left list folds: test ledger
Goal: picking a section with lines under it in our left list opens them with the controller.
Code: Options.lua (menu.FoldBeforeClick), Dev/PadFoldTest.lua (/cine debug padfold)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the controller cursor on a line run PreClick / OnClick? | forever | source: NO, SmartNavigation.SelectButton calls OnSmartNavSelect (Blizzard_CategoryList.lua, SmartNavigation.lua:710) | read 2026-12-19; run 1 step 2 |
| Q2 | Does the line's OnEnter run before that select, with GetCurrentButton = the line? | forever | source: yes (RunCurrentButtonEnterScript > FocusEnter first) | run 1 step 3 |
| Q3 | Folding from OnEnter: lines drawn, cursor kept, nothing blocked, no new taint? | forever | open | run 1 steps 3, 4 |
| Q4 | A redraw mid-walk: does the cursor stay sensible? | forever | open | run 1 step 4 |

## 2026-12-19 change of plan
The user: the bug happens with the mouse too in gamepad mode; "create an automated test to fix". Source: a mouse press on a line with the gamepad UI on moves the cursor first (FrameControlsManager.lua:721 TrySelectButton), the same OnSmartNavSelect. Fix built in Options.lua (menu.PadFoldHover); the test now makes the presses itself from the game's parts. Not shown by it: the real order of a real press (Q2), and no new taint from the hover hook on real input.

## Plan tree
Q3 yes + Q4 yes -> move the OnEnter hook into Options.lua (menu.PaintArrows), gated on the cursor. Q3 lines not drawn -> the log's "ran:" order says why (OnEnter after the select, or cursor not on it yet). Q3 blocked / taint -> the hover hook taints: drop it; other way: all our sections marked open before the pick is not possible without drawing all, so report. Q4 no -> the log shows which line the cursor ended on.

Also found (not tested here): menu.PlatesLineClick and menu.OpenLineDefault hang on PreClick / PostClick too, so the controller skips them.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q1992 | 2026-12-19 | padfold (by hand) | stopped at step 2: the user saw the bug (mouse too) | replaced by the self-running test |
| qc087 | 2026-12-19 | padfold | Q3 with pressed-by-test input: 6 PASS; control 0 of 4 opened, fix 4 of 4 by pad and by mouse; 3 shots read | Real presses (Q2, Q4). blocked +32 from the test's own calls (known.lua padfold-test-own-presses). NEW Q5: after a mouse press the list made again, the pressed frame can hold another line ("holds Dev"): does a real click then fire on it? Only a real mouse click shows it |

## Undone (2026-12-19)
The user: "ok well undo that". Fix, test, toc line and known-error entry removed; the bug stands. A-to-expand: not possible without redrawing the list from our code (source). Offered, not decided: every section kept open with the gamepad UI on.

## 2026-12-19: A opens a closed line (probe, not built)
The user asked for a plan, then "Build and queue it". A is bound by the game with SetOverrideBindingClick(UIParent) (InputFunctionBinding.lua:49) to SmartNavigation.Click, which on a line only runs ActivateCategory. Idea: while the cursor is on a closed arrow line, bind PAD1 to a secure type="click" button on the line's Toggle, so the game's code opens it and makes the list again. This replaces "not possible without redrawing from our code" above.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q6 | Does our override binding win over the game's A, and stay through cursor moves? | forever | open | padopen steps 3, 4; every move logs GetBindingAction |
| Q7 | Secure click on Toggle: list made again with nothing blocked, on a line the fold wrote (Visions) and one it never wrote (a group under it)? | forever | open | padopen steps 3, 4 |
| Q8 | Where is the cursor after the redraw? | forever | open | padopen steps 3, 4 |
| Q9 | Does D-pad left already reach the arrow? | forever | source: likely (Utility.FindButtons takes any Button) | padopen step 2 |

Plan tree: Q9 yes -> tell the user; the binding only if they still want A on the line. Q6 yes + Q7 clean -> build in Options.lua (menu), bind on cursor move, unbind in combat. Q6 no -> log shows who bound last: bind after it. Q7 blocked on Visions only -> our tainted flag is the cause: stop the fold writing flags with the gamepad UI on, or keep sections open. Q7 blocked on both -> drop it; keep-all-open is what's left. Q8 moved -> put right only if it can be without calling SmartNavigation from our code.

### Run qea2d (padopen, Forever, 2026-12-19): the probe's answers
- Q6 YES: A reached our button; the game never bound over it.
- Q7: 6 presses on Interface, Info, Nameplates: 0 blocked, 0 errors, out of a fight. A fight after a pad open: not tested.
- Q8: the cursor stayed on the line pressed.
- Q9 YES: D-pad left puts the cursor on the arrow. (Once the Cinematic line opened with the cursor on its arrow and no press of our button logged: how is not known.)
- The user's issue "it takes 2 a presses to open": the three lines had the flag open with no lines drawn, so the first press flipped it shut. Fix for the build: when the line is not drawn open and its flag says open, set the flag false before binding. That the flag is left open by our fold after the cursor's select is from the code, not logged.
- Step 5 (A on an open line goes to the page): skipped by the user.
- Screenshots 073302, 073310 opened: the lines drawn.

## Reevaluation before run 4
- Broke: run q0609's test assumed one press per wait and a cursor that stays put,
  and its fight step passed with no fight going and Options shut.
- Unknown: only Options in a fight after using the pad A: whether it opens with
  the controller, A on a closed line is the game's, nothing is blocked. One
  press, and A given back on open lines and on close, are settled (q0609).
- Covers: /cine debug padopen step fight (waits in a fight on a closed line,
  then one press). Not covered: retail, other addons' lines.

## 2026-12-19: built (menu.pad)
A on a closed line of ours clicks its arrow through CinematicPadOpen; a stale
open mark is cleared first. Offline: Tools/offline/listclick.lua, 10 pad checks,
ALL PASS.

### Run q0609 (built menu): DONE 2 pass, 2 fail; errors +0, blocked +0
- One A opened Cinematic, Interface and Nameplates, one press each, stale open
  marks cleared first (counter 1 to 3). The "open" FAIL was the test: it counted
  a second press on another line.
- A went back to the game's on each line once open. The "again" FAIL was the
  test: the cursor had moved to a closed line (Nameplates), which then opened.
- "fight" verdicts are empty: the fight had ended and Options was not open
  ("in fight false | cursor: none"). NOT TESTED: Options in a fight.
- Test fixed: proven steps left out; the fight step now waits for a closed line
  while in the fight before it judges.

### Run q0616 (fight): DONE 3 pass, 1 fail; blocked +110
- Settled: Options closed gives A back; opened in a fight with the controller,
  A on a closed line is the game's and our button is not clicked.
- The FAIL is not the A button. The saved stack of the first blocked line:
  cursor moves to a line (the game's) -> SelectCategory -> our page's first
  show builds its tabs (Options.lua FolderTabs, CreateFrame) in the fight ->
  SmartNavigation refreshes its buttons under our code -> SetAttribute blocked.
  The other 109 lines saved no stack. Claimed by the session "Console flight
  path times" (the queue's error sweep).

### Fix for the q0616 lines (menu.held)
A page not shown yet is not built in a fight with the gamepad UI on: a line in
its place, opened at the fight's end. Offline: listclick.lua "held" checks ALL
PASS. In game: padopen step fight walks the list mid-fight.

### Run q7ca4 (fight, with menu.held): DONE 3 pass, 1 skip; blocked +0
- The user's issue: "pressing a takes me to the main cinematic row". In the log,
  in the fight, the cursor went from Camera and from Atmosphere to the
  Cinematic line. Ours is unbound there (PASS): it is the game's A. Cause not
  known, nor whether it happens without menu.held.
- 0 blocked over the step, but the walk was skipped partway: only section lines
  were walked and the held count was not logged. The q0616 fix is NOT confirmed.

## 2026-12-19: A jumps to the top line in a fight (probe)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q10 | Who moves the cursor to the Cinematic line after the game's A, and does it happen out of a fight too? | forever | open | padopen steps before, fighta: SettingsPanel / SmartNavigation post-hooked, a stack on each move to Cinematic |
| Q11 | Does it happen on a page built before the fight (never held by menu.held)? | forever | open | fighta: built page press, then new page press |
| Q12 | Walking deeper unbuilt lines in a fight: picks held, nothing blocked? | forever | open | fighta walk |

Plan tree: jumps out of a fight too -> the game's own, or our redraw: the stack
says; ours -> fix there. Only in a fight and only on new pages -> menu.held: give
the held page something the cursor can take, or don't hold that case. Only in a
fight on built pages too -> not menu.held; the stack names the caller. No jump
seen -> not reproduced; say so. Holding is not switched off in the fight (that
brings q0616's blocked lines back): a built page is the "off" case.

### Closed 2026-12-19
The user: the list is much better, and settings are not something to mess with
in a fight. Q10-Q12 not run (queued probe removed): the jump to the top line in
a fight stays, cause not known; the held-page fix is checked offline only.

## 2026-12-19: the mouse (a ► on closed lines with the gamepad UI on)
The user: "Mouse, add the ►". Arrow drawn pointing right on closed lines; a
stale open flag is cleared at the 0.15 s look (never from inside a click).
Offline: listclick.lua "arrow:" checks, ALL PASS.

### Run q3ffa (padopen mouse, Forever): DONE 1 pass; errors +0, blocked +0
- Shot 103405: 6 closed lines with the arrow. Shot 103412: one click on
  Combat's opened it (also in the log).
- The PASS verdict itself was weak: it read Interface, open before the first
  click, clicked twice. The step now counts only a click on a closed line
  (not rerun).
