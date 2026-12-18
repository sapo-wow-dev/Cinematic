# Post-mortem: Settings default to 50%
Date: 2026-12-18. Runs: 3 (budget 3), 2 wasted. Ledger: (none)

## Runs (from the queue's history)
  run 1 q0181 atmosphere tintcards | why first | answers: Do the five phase cards read 50% by default, does Night at shown 100% store 0.8, does 50% store nothing, do the cards still sit apart | forever STOPPED pass=19 fail=1 skip=0  WASTED (stopped)
  run 2 q81f1 atmosphere tintcards | why test-bug | answers: Does Night at shown 100% store 0.8, does 50% store nothing; the 50% cards already passed in q0181 | forever DONE pass=55 fail=4 skip=0  WASTED (test-bug)
  run 3 qdbd9 atmosphere tintcards | why test-bug | answers: Do the 4 Zones fails of q81f1 pass when the test matches the drawer and pill layout | forever DONE pass=60 fail=0 skip=0

## What went wrong
- q0181: my new check's message had an unescaped percent sign ("100% shown" read as the format code "% s"), so the step stopped with a Lua error right after the five 50% cards passed.
- q81f1: the Zones part of tintcards was already out of date before this work (a9e996bb moved the moods into a drawer under the Mood pill and made the Place picker a pill): 4 fails, none from the 50% change. It was first seen only because q0181 stopped early, and the earlier run of this step never reached it.

## What would have caught it before the run
- q0181: running the new lines once through the offline stand-in (it runs Dev steps, with no real layout) would have hit the format error. I did not run Dev/AtmosphereTest.lua offline before queueing; only luacheck, which cannot see a bad format string.
- q81f1: the Zones fails are from commits a9e996bb and be3a674d, which changed the page without running this step. FindUnder skips hidden frames, so a control in a shut drawer reads as "not found".

## Changes made because of it
No kit, queue, preflight or skill change made. Fixed in the test itself: Dev/AtmosphereTest.lua (the escaped percent in the Night at 100% verdict; the Mood drawer opened before the chips are looked up; the Place picker found by isPlacePill). A change that would have saved run 1: a lint over Dev/*.lua for a ("..%.. "):format( string with a lone percent sign (like stepslint). It needs a small script that parses the string literals before :format, and I have not written it. Run 2's cause (a page changed without its step) would need the commit check to name the Dev steps that touch a changed page; not looked into.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
