# Post-mortem: Blob/ore dots disappearing
Date: 2026-12-22. Runs: 16 (budget 3), 12 wasted. Ledger: Tools/tests/second-map.md

## Runs (from the queue's history)
  run 1 qc94d copyplay vanish | why first | answers: Where do dots/areas vanish: at the SetTracking flip, a pass that heard fewer dots, or the hand-over between ours and the game's; are dots lost while in view; how long between pass starts | forever DONE pass=2 fail=0 skip=0
  run 2 qaf43 copyplay blobflip | why new-question | answers: How long the quest area and the dots take to come back after each pass; who re-applies the tracking list (stack); whether passes no longer start with a window under the pointer | forever DONE pass=4 fail=0 skip=0
  run 3 q92a5 copyplay record | why new-question | answers: What the dots and the quest area do around each pass and each tracking flip while playing, frame by frame; when they vanish against the timeline | forever DONE pass=1 fail=0 skip=0
  run 4 q6aa1 copyplay areaalways | why new-question | answers: Which of five looks matches the game's minimap rim; is there a double rim while the game's fades in; does ours stay through every pass; cost | forever DONE pass=7 fail=0 skip=0  WASTED (test-bug)
  run 5 q8ccb copyplay lookvideo | why test-bug | answers: Which of five looks matches the game's minimap rim when ours is alone during a pass; whether ours is there through the whole pass | forever DONE pass=2 fail=0 skip=0  WASTED (test-bug)
  run 6 qb97b copyplay lookvideo | why test-bug | answers: Which of five looks matches the game's minimap rim when ours is alone during a pass; whether ours is there through the whole pass | forever DONE pass=3 fail=0 skip=0  WASTED (test-bug)
  run 7 q120a copyplay record | why test-bug | answers: Do dots vanish while walking near several; what the timeline says at that moment (list lost, pass cut, tracking flip, camera turning) | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 8 q8571 copyplay record | why test-bug | answers: Which quest ids the game draws that ours does not (watched vs on map vs other) | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 9 q99cb copyplay areaeach | why test-bug | answers: Which quest id, if any, gives an area on the copy (and where), so ours can draw the game's outline during a pass | forever DONE pass=3 fail=0 skip=0  WASTED (test-bug)
  run 10 q1b25 copyplay areaeach | why test-bug | answers: Which quest id gives the area the game draws on the warrior; whether the log has it | forever DONE pass=3 fail=0 skip=0  WASTED (test-bug)
  run 11 q73a7 copyplay lookvideo | why test-bug | answers: Is it the look (ring draws nothing here) or drawing several quests at once that showed no area in q8571 | forever DONE pass=3 fail=0 skip=0  WASTED (test-bug)
  run 12 qfcbc copyplay record | why test-bug | answers: Does our area stay up through every pass with look 2 (no gap); do merged dots explain the ore count difference (real vs drawn) | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 13 q4c0a copyplay record | why test-bug | answers: Does the drawn dot count now match the real minimap's (touching ores drawn as two); does our area stay up with look 2 | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 14 q926b copyplay dotcount | why test-bug | answers: How many dots the real minimap shows vs the count ours drew; whether touching dots are drawn as one | forever DONE pass=5 fail=0 skip=0  WASTED (test-bug)
  run 15 qb30c copyplay dotcount | why test-bug | answers: Is a close pair drawn as one dot or two; does the cluster split fire (the pass line says so) | forever DONE pass=5 fail=0 skip=0  WASTED (test-bug)
  run 16 qfd81 copyplay dotcount | why test-bug | answers: Did the split fire on the pair; where each dot sits vs the real pair | forever DONE pass=5 fail=0 skip=0

## What went wrong
- Runs 4-6: the step only checked that our area was ON, never that it had a quest to draw. The character had no super tracked quest, so ours drew nothing in three runs that all passed. The shots also lag about 1.5 s, so "during a pass" shots showed the game's area (run 4). Judging looks needed a recording.
- Runs 7-8: `record` passed with no recording and logged nothing about ours, so "ours drew no area" had no reason in the log.
- Runs 9-11: three runs to learn that quests are drawn when tried one at a time, and that the "ring" look I picked draws nothing; the lavender I read as ours in run 6 was the game's own fading in. Reading the five looks in the first recording against the pass times would have shown it.
- Runs 12-13: `record` clicked through in 9 s with no recording and passed (1 whole pass); the widest-gap probe could not tell one dot from two (a dot is heard over up to 30 units).
- Runs 14-15: the step counted ours before the pass ended (first count 0), did not print the timeline, and the first spot had no close pair; the user was also in a fight in run 14.
- The first answer I gave for "dots vanish" (scan less when still) was rejected by the user; the goal was never reproduced for dots (0 lost in view in about 40 passes).

## What would have caught it before the run
- A verdict that the thing under test has data (a quest to draw, 3 whole passes, a close pair in view) instead of only "on".
- Reading the game's quest blob code (QuestBlobDataProvider) and the sweep's header (the game answers only for the real mouse, the area edge ignores alpha) before the first area run: it says why a pass moves the map and flips tracking.
- Taking the recording's timestamps against the log before choosing the next run, one frame strip at 2 fps instead of single frames.

## Changes made because of it
- Dev/MinimapCopyTest.lua:778 `record` now fails unless 3 whole passes ran (it passed with 1 in runs 12-13).
- Dev/MinimapCopyTest.lua:799 and :836: `areaalways` and `lookvideo` fail unless ours has a quest to draw.
- Dev/MinimapCopyTest.lua:856 `areaeach` (one quest's area per pass, with ids and clock times) and :901 `dotcount` (ours counted after each pass, shots of the real minimap, the timeline's pass lines and each dot's place).
- Dev/MinimapCopy.lua:471 OnWindow: no pass starts with a window under the pointer (12 of 25 passes were cut before, each still flipping tracking).
- Tools/offline/minimapcopytimeline.lua pins the compare, the timeline on/off, OnWindow and the cluster split (19 checks).

## Cause
cause: test-bug
