# Post-mortem: Support: Controller Forever
Date: 2026-12-11. Runs: 6 (budget 3), 3 wasted. Ledger: Tools/tests/cf-flicker.md

## Runs (from the queue's history)
  run 1 q9206 addonkit ControllerForever | why first | answers: Does every Controller Forever frame on screen get covered (no NOT COVERED), do its rows hide, stay hidden and come back, and which differences from the baseline does it make (to declare with AddonKitExpect)? | forever DONE pass=11 fail=1 skip=20
  run 2 q8b7e cfsupport  | why next-build | answers: With Show on Press at 50%, does CineMode fade the bar with no flicker and give its 50% back? Is a chat window its Chat Skin sets followed with no flicker? Do its 12 own rows hide and come back? Does the login veil leave our hidden row hidden and the buttons come back after? Does Quest talk stay away from its talk box? | forever DONE pass=17 fail=3 skip=0  WASTED (test-bug)
  run 3 q4441 cfsupport solo parts rows veil afterveil talk back | why test-bug | answers: Does each shown part's row hide and come back? Does the Gamepad action bars row stay hidden through its login veil and come back when let go? Is its talk box up with no Quest talk window of ours? | forever DONE pass=8 fail=2 skip=0
  run 4 q8576 cfsupport solo parts rows veil afterveil back | why next-build | answers: After a login with the Gamepad action bars row hidden, do its buttons come back when the row lets go? Does each shown part's row hide and come back once its veil is over? | forever DONE pass=6 fail=2 skip=0  WASTED (test-bug)
  run 5 q6c32 cfsupport solo parts rows veil afterveil back | why test-bug | answers: Before our row, at which alpha does it hold each shoulder button? After its veil and our let-go, whose value is each one at (its lastFade, our base)? Is the missing-buffs row at 0 by its own write or ours? | forever DONE pass=5 fail=3 skip=0  WASTED (test-bug)
  run 6 q4cfc cfsupport solo parts rows veil afterveil back | why test-bug | answers: Through its login veil with our row hidden, are all its shown buttons hidden, and do the ones it has up come back when the row lets go? Does each part it has up hide and come back with its row? | forever DONE pass=6 fail=0 skip=0

(Also on this session, not listed above: qf674 cfflicker layoutfade, the
player's case, no flicker; two hand-off verdicts failed on calls never drawn;
q6dd5 addon kit rerun, 0 FAIL.)

## What went wrong
- q9206: stance chip and bag counter NOT COVERED: FadeWithRow given groups
  "stance" and "bags", which don't exist; it faded nothing, silently. A real
  support bug, found by the kit as meant.
- q8b7e: three test bugs. The veil step forced a row across a reload, and
  frame keys reset at every login by default (Core.lua:7177). The rows check
  read "visible and alpha", so a row that hid itself read 0. The talk step read
  the Box style's frame while its Cinematic band was up.
- q4441, q8576: "its buttons stay at 0 after a login with our row hidden".
  The 0 was its own: it keeps six shoulder buttons at 0 (q6c32). I built a fix
  on the wrong reading (proven only by a stand-in I wrote to match it), then
  took it out. Its missing-buffs row the same: its own 0.
- q6c32: the probe run that should have been in q4441.
- qf674: hand-off counts judged our hook's writes inside its own SetAlpha
  call, which are never drawn.

## What would have caught it before the run
- The group mistake: a check that FadeWithRow's group exists (now there).
- The 0s: logging whose alpha each judged frame is at (its last write and
  ours) in the first run, and a "before our row" reading; the first kit run
  (q9206) already showed "its base 0.00" on those shoulders, unread.
- The veil step: Core.lua's frame-key reset, found by grepping frameForce
  before writing a step that forces a row across a reload.
- An offline stand-in written to match my reading proves the reading, not
  the game: it needs a game reading first.

## Changes made because of it
- Frames.lua:17680-17684: FadeWithRow notes a group that isn't one
  (ns.fadeGroupMisses); Tools/offline/controllerforever.lua:139 fails on it.
- Dev/ControllerForeverSupportTest.lua:47-70: OwnBase() and Probe(), both
  sides' alpha per judged frame; checks judge only frames up by its own write.
- Dev/ControllerForeverSupportTest.lua:390: the veil step unticks Reset frame
  keys after a reload (kept, put back) and checks the row survived the reload.
- Dev/ControllerForeverFlickerTest.lua: layoutfade verdicts judge the drawn
  alpha, not hand-offs.
- Tools/offline/controllerforever.lua:161: pins "a button it keeps at 0 stays
  at 0 when our row lets go" so the wrong fix can't come back.
- Not made: Probe() belongs in the test kit for every addon test (a kit
  r:Probe(frame) with the entry's base/applied/own). Needs a kit change in
  Dev/TestKit.lua; left for the next /test-retro.

## Cause
cause: test-bug
