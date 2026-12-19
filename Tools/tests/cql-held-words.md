# CQL word[seconds] (autorun[15])

Offline: `Tools/offline/heldwords.lua`. In game: `/cine debug heldword` (Dev/RuleWordsTest.lua).

## Runs
- q62fc, 2026-12-19, Forever, level 43 druid, Stormwind: 3 pass, 0 fail, 0 errors.
  `not always[5]` standing still: fade from 5.15 s, gone 6.37 s (no event at 5 s: the watch's own wake).
  `not autorun[5]` auto-running: fade from 5.26 s, gone 6.47 s. Stop: minimap back.

## Not run in game
- The camera director's wake for a camera row's or trigger's `word[seconds]` (Director.lua).
- The rule editor's chip label and tooltip line.
