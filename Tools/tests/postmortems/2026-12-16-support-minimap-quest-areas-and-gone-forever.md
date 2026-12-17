# Post-mortem: Support: minimap quest areas and ? gone (Forever)
Date: 2026-12-16. Runs: 9 (budget 3), 3 wasted. Ledger: Tools/tests/quest-area-reveal.md

## Runs (from the queue's history)
  run 1 qa776 minimapareas  | why first | answers: Are the blue areas and icons held hidden while the minimap is up? Do they come back after a fade with the same blob alphas? Does a Reveal quest keep them on? | forever DONE pass=12 fail=3 skip=0  WASTED (setup)
  run 2 q2f19 minimapareas  | why setup | answers: With the three addons on: are the blue areas and icons held hidden while the minimap is up? Is the map really faded (seen 0) in step 3, and are areas and icons then hidden? Do they return with the same alphas? | forever DONE pass=12 fail=3 skip=0  WASTED (setup)
  run 3 qf1f4 minimapareas  | why setup | answers: With the three addons on: are the blue areas and icons held hidden while the minimap is up? Faded: hidden by design, are they back after? Does a Reveal quest keep them on? | forever DONE pass=15 fail=0 skip=0
  run 4 q2ad2 questarea 4 6 | why new-question | answers: Q8 (questPOI flipped: does the drawn area go?) and Q9 (Quest POIs tracking off: does it go? is there such an entry?), ledger quest-area-reveal.md | forever DONE pass=5 fail=1 skip=0
  run 5 qe11a questarea 4 7 | why new-question | answers: Q10 to Q15 in the ledger quest-area-reveal.md: are areas drawn with nothing super tracked, does our reveal bring the faded map up, are the areas hidden by us while faded, the watch flip, the super tracked control | forever DONE pass=5 fail=1 skip=0
  run 6 q0142 questarea 8 | why new-question | answers: Q16 in the ledger quest-area-reveal.md: what holds the minimap up when it should fade | forever DONE pass=0 fail=0 skip=0  WASTED (setup)
  run 7 q55da questarea 7 | why setup | answers: Q11, Q12, Q15 in the ledger quest-area-reveal.md: with nothing super tracked, does our reveal bring the faded map up, are the areas hidden by us while faded, and the super tracked control | forever DONE pass=4 fail=0 skip=0
  run 8 q44b5 questarea 9 | why new-question | answers: Q17: does a map raised after a fade draw the quest ring when it was never faded in the same step? Q18: what brings the ring back (blob values by hand, zoom nudge, Show in Minimap off, super track then clear)? | forever DONE pass=3 fail=0 skip=0
  run 9 q174c questarea 9 | why missed-state | answers: Q17: map never faded in this session draws the ring with nothing super tracked? Q18: does SetMapForQuestPOIs or a watch off/on bring the ring back after a fade (D-F did not)? | forever DONE pass=3 fail=0 skip=0

## What went wrong
- Runs 1-2 (qa776, q2f19) and 6 (q0142): the tests assumed Cinematic was fading the minimap. The user's dev profile has Show in: Minimap off, so no managed entry existed and nothing ever faded; each run measured a state no player had. Runs 4 and 5 (q2ad2, qe11a) lost their fade questions to the same cause.
- Runs 8-9: the first "baseline" shot was taken with the map already faded (CineMode came on before the map was raised), so run 9 had to repeat it.

## What would have caught it before the run
- Reading the user's saved profile for showInMinimap before queueing (the preflight rule: check setup on disk first), or the step logging at once that the minimap had no managed entry. The step 8 holder probe had no verdict for that state.

## Changes made because of it
- Dev/QuestAreaTest.lua:63 MapShows now sets showInMinimap true itself (undone by the kit), and the step list's settings include it.
- Frames.lua (/cine debug minimap, the "not faded by Cinematic now" line) prints the reason there is no entry: CineMode, ignored, left alone, another addon, page handled.
- Dev/QuestAreaTest.lua step 9 raises the map before CineMode comes on and logs "map up at start" and "areas hidden by us" so a baseline is checked in the log.
- Not made: a kit-wide check that a managed entry exists before any fade question; it would need each test to name the frame it expects, which is a later kit change.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: setup
