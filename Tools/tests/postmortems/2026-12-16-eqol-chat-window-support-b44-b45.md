# Post-mortem: EQOL chat window support B44 B45
Date: 2026-12-16. Runs: 4 (budget 3), 3 wasted. Ledger: Tools/tests/eqol-chat-window.md

## Runs (from the queue's history)
  run 1 q8089 eqolchat  | why first | answers: Is EQOLChatFramePrototype hidden by the Chat window row while it sets its own alpha; is the prompt line and every frame under the window hidden; does a detached tab's window hide; do a line, scrolling up and typing bring it up; what the window is parented to and which fields the chat object has; does ApplyEnabled turn the window on in-session; what the game's chat does after turning it off and a reload | forever CUT-OFF  WASTED (cut-off)
  run 2 q7e58 eqolchat 1 2 4 11 | why test-bug | answers: Does the prompt line stay hidden under a hidden Chat window row after its own SetAlpha(1), and is nothing under the window visible | forever DONE pass=14 fail=0 skip=0  WASTED (test-bug)
  run 3 q0895 addonkit EnhanceQoLChatSocial | why test-bug | answers: Does EnhanceQoL's chat window change any probed field against the baseline that no AddonKitExpect declares, and is every frame on screen covered | forever DONE pass=12 fail=0 skip=20  WASTED (test-bug)
  run 4 q991b addonkit EnhanceQoLChatSocial | why test-bug | answers: Do the 18 declared chat rows now pass, do the 2 PlayerFrame alpha differences repeat, why does ChatFrameChannelButton.visible differ | forever DONE pass=12 fail=0 skip=20

## What went wrong

- Run 1 (q8089, first): the run itself was fine (all 11 steps ran, 24 PASS 2 FAIL), but the queue recorded it CUT-OFF because a later reload at 02:06 ended it before the queue read its result. Counted as wasted without being a bad run.
- Run 2 (q7e58): a re-run of steps 1, 2, 4, 11 for one fix: the prompt line (it ignores its parent's alpha) was handed to the fader with own=false, so its own SetAlpha(1) wake showed it for 2 s under a hidden row. The offline stand-in (eqolchat.lua) did not check how the prompt line was handed over, so it passed 22 checks with the bug in.
- Run 3 (q0895): the kit diff showed 20 FAIL because Support/EnhanceQoLChat.lua said "no expectations yet". I wrote that line believing the alone stage sees the game's chat; the ready recipe turns the window on, so 18 chat rows differ by design. The addon-kit run could not have been avoided, but the declarations could have been written from run 1's own probe list.
- Run 4 (q991b): rerun only because my AddonKitExpect lines used a `local KIT = "..."` variable. diff.py reads the file text with literal strings only, so none matched. No game run was needed: re-diffing the saved q991b log with literal names gave 0 FAIL.

## What would have caught it before the run

- Run 2: an offline check that the prompt line is handed over with own alpha and hook (a spy on ns.AddFoundFrame). It now exists and fails on the old code.
- Run 4: a warning in diff.py's text reader for any ns.AddonKitExpect call it cannot read. It now exists.
- Run 3: after run 1's probe list (chat fields, parents of ChatFrameMenuButton/QuickJoinToastButton), declaring the replaced chat rows right away. Not enforced by anything.

## Changes made because of it

- Tools/offline/eqolchat.lua:44-51 (spy on ns.AddFoundFrame) and the check "2 prompt line follows its own alpha and its hook": 23 pass now, and with Fade(input, false) put back in Support/EnhanceQoLChat.lua it FAILS on both clients.
- Tools/addon-kit/diff.py:141-155 (expectations()): prints "BAD ns.AddonKitExpect in <file>:<line>: all four arguments must be literal strings" for a call it cannot read; proved by putting a variable back in Support/EnhanceQoLChat.lua (reported line 135).
- Not changed: the queue counts a run cut off by a later reload as wasted; it would need to read the result before judging. Not done here.

## Cause

cause: test-bug (runs 2, 3, 4); run 1 other (counted cut-off)
