# CQL word[secs:n] (autorun[secs:15])

Offline: `Tools/offline/heldwords.lua`. In game: `/cine debug heldword` (Dev/RuleWordsTest.lua).

## Runs
- q62fc, 2026-12-19, Forever, level 43 druid, Stormwind: 3 pass, 0 fail, 0 errors (the form was
  then `word[5]`, since replaced by `word[secs:5]`).
  `not always[5]` standing still: fade from 5.15 s, gone 6.37 s (no event at 5 s: the watch's own wake).
  `not autorun[5]` auto-running: fade from 5.26 s, gone 6.47 s. Stop: minimap back.
- q7b25, same character, `[secs:n]` form, step still: FAIL, minimap at zero by 1.07 s, 0 errors. Cause
  not known: the log didn't say whether it started down or the rule was refused. The step now brings the
  minimap up first and logs the rule's reading.
- q3f3a, same character, step still with the minimap brought up first: PASS, 0 errors. "read, shows
  true, a count due in 5.00 s", minimap 1.00 to 5.0 s, fade from 5.22 s, gone at 6.41 s. So the game
  reads `[secs:5]`; q7b25 most likely began with the minimap on its way down (not proven).

## Not run in game
- The camera director's wake for a camera row's or trigger's `word[secs:n]` (Director.lua).
- The rule editor's chip label and tooltip line.
