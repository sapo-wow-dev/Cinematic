# Post-mortem: Support: channel lines on another chat tab don't peek
Date: 2026-12-10. Runs: 6 (budget 3), 1 wasted. Ledger: (none)

## Runs (from the queue's history)
  run 1 q1c33 chattab  | why ? | answers: ? | forever DONE pass=1 fail=7 skip=0
  run 2 qa313 chattab  | why ? | answers: ? | forever DONE pass=1 fail=7 skip=0
  run 3 q7f7c chattab  | why ? | answers: ? | forever DONE pass=0 fail=2 skip=0
  run 4 qf611 chattab  | why ? | answers: ? | forever DONE pass=0 fail=2 skip=0
  run 5 q7f25 chattab prat I P J | why new-question | answers: Does a burst of channel lines on a selected spam tab under Prat all come up as line copies, or are some dropped (line not found, copied nearby, filter not called for the tab)? Do real lines over 90 s all come up? | forever DONE pass=2 fail=1 skip=0  WASTED (test-bug)
  run 6 q00a2 chattab prat I J | why test-bug | answers: Is J's miss real (no copy, no peek) or the check's (a copy made with Prat's rewritten text)? If real, which step drops it? | forever DONE pass=1 fail=1 skip=0

## What went wrong
- q7f25: J line 6 read "MISSED" with nothing logged after the tab's filter call, so the run couldn't tell a real miss from a bad check. q00a2 showed its three "misses" were on screen: the check searched the copy for the message's raw text, and messages ending in a space ("...WC ", "x2 PST ") show without it.
- Runs 1-4 (earlier rounds, before this support case's J and P) predate the --why/--answers fields.

## What would have caught it before the run
- A watch on every outcome of a peek (copied, line not found, copied nearby, window not shown) from the start: a "miss" with "tab copied" next to it is the check's fault on sight. And checking a line against what's on screen by trimmed text, as the window draws it.

## Changes made because of it
- UI/Chat.lua:868 (and the "line not found", "copied nearby", "window not shown" calls): ns.chatFilterWatch reports every outcome of a peek, nil outside tests.
- Dev/ChatTabTest.lua:133 InCopy trims the text and searches every copied line, not just the newest; J logs each line's filter calls, and a miss logs its text, the copy's lines and the window's newest line, with a screenshot.

## Cause
cause: test-bug
