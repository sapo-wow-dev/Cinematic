# Post-mortem: Russian language visual test
Date: 2026-12-22. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/cyrillic.md

## Runs (from the queue's history)
  run 1 q6eb8 cyrillic keep toruRU builtruRU | why first | answers: Q7 for ru after the Locales/Options changes since q501f (2026-12-06): any Russian line cut or boxed; shots of every page read | forever DONE pass=1 fail=1 skip=0  WASTED (setup)
  run 2 q504d cyrillic keep toenUS builtenUS toruRU builtruRU | why setup | answers: Q7 for ru after Locales/Options changes since q501f (2026-12-06): Russian lines cut or boxed; shots read | forever DONE pass=4 fail=1 skip=0
  run 3 q9996 cyrillic toruRU builtruRU | why next-build | answers: Q7 ru: the 8 shortened lines (Hide/show key, While out, Error messages, Dungeon done, Explore progress, New mount or pet, Group takes a hit, Group targeting prompt) no longer cut or overlapping | forever DONE pass=1 fail=1 skip=0
  run 4 q4c49 cyrillic toruRU builtruRU | why missed-state | answers: Q7 ru: Dungeon cleared, Next card, Classic (old), Cast Bars no longer cut | forever DONE pass=2 fail=0 skip=0

## What went wrong
- Run 1 (q6eb8, wasted, setup): builtruRU needs the English baseline, which was gone ("kept (none)"); I queued Russian alone, so it failed at once.
- Run 3 (q9996): shortened by key name, but "Dungeon cleared" was a second key with the same Russian words as "Dungeon done"; four exact-fit "spills" lines were left too.
- Two queue attempts were refused first: step numbers (the queue wants keys), then a one-off file lock on Dev/TestQueueList.lua.

## What would have caught it before the run
- Run 1: reading CinematicDB's baseline note, or `cyrillicsteps.py show` (it knows when there is none), before queueing.
- Run 3: grepping ruRU.lua for the Russian text, not the English key, finds every key that shares it (Dungeon done and Dungeon cleared).

## Changes made because of it
- Tools/cyrillicsteps.py:27-31: queues step keys (keep, toenUS, builtenUS, to<lang>, built<lang>) instead of numbers, and passes --answers, so the helper that knows the baseline rules can actually queue.
- Not made: a preflight in the test itself that queues the English steps when no baseline is saved (builtruRU's Fail line only says it). It would need Dev/CyrillicTest.lua to run toenUS/builtenUS itself first.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: setup
