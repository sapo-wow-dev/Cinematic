# Post-mortem: Visions behavior previews: 7 main tabs
Date: 2026-12-11. Runs: 3 (budget 3), 1 wasted. Ledger: Tools/tests/vision-previews.md

## Runs (from the queue's history)
  run 1 qb077 vispreview  | why first | answers: Each of the 7 Vision previews (Vitals, Roll, Quest, Range, Emote, Damage, Duel): shown at its page's top overlapping nothing; its scene follows the Vision's real rules; watched rows are the page's own and pointing lights them; held under the path bar when scrolled and back after; cost under 0.2 ms a tick | forever DONE pass=285 fail=3 skip=0
  run 2 q682c vispreview  | why next-build | answers: Under 0.2 ms for Vitals and Range; 0 bytes for Roll; Emote card visible on the stage (or the logged level/strata line names why not); Vitals edges visible at 64%/16%; what shortens the Vitals page 60 px after the pin; Damage preview hidden behind the meter-off gate; Quest/Range/Roll shots readable | forever DONE pass=235 fail=9 skip=1  WASTED (test-bug)
  run 3 qcab2 vispreview vitals range emote scroll cost | why test-bug | answers: Emote card on the stage, visible; Vitals edges at 40%/16% and its hold/release length probe (what makes the page 60 px shorter); Range rows are the page's own; costs again after the fixes | forever DONE pass=152 fail=4 skip=0

## What went wrong
- q682c (wasted, test-bug): each section's Rules ran inside a pcall, and Rules call r:Sleep, which yields;
  5.1 can't yield across a pcall, so Vitals' and Emote's rules stopped midway and the Vitals length probe
  never ran. Also Range's first watched part was a When pill since another session's place-card redesign.
- qcab2 (avoidable, part): two of its 4 fails were the test's: "pointing changes the words" can't hold where
  the words with nothing pointed at already tell of that part (Range's Nameplate, its first one on); the
  scroll step read its "before" range from the page canvas's scroll and DevPinBack its "after" from the
  pin's own (537.79 vs 484.44 on tabbed Vitals; the in-step probe on the pin's scroll held 81 = 81).
  The Emote card with no rect was real, and logged too thinly (no holder rect, no points) to find its cause.

- q737f (run 4): Range's stage drew nothing and every check passed: only Emote had an on-screen check.
  The guard count sat at the end of a long fields line and was cut off.

## What would have caught it before the run
- The pcall: reading the kit's r:Sleep (a coroutine yield) before wrapping step code in pcall.
- The words check: reading each Vision's Explain for the no-hover case against the first point.
- The two scrolls: DevPinBack's own range source (pin.scroll) read next to the step's.
- The Emote card: logging each frame's points and parents the first time a rect came back nil (run 2).

## Changes made because of it
- Dev/HealAurasTest.lua:1590 Rules called straight, never in a pcall (the kit catches a step's error).
- Dev/HealAurasTest.lua:1601 + Visions/HealVisionFrames.lua:2561 any watched row whose words carry the label
  (preview:WatchedRows), not the first one watched.
- Dev/HealAurasTest.lua:1614 pointing passes on words naming the part, or new words.
- Dev/HealAurasTest.lua:1663 the scroll step measures on the pin's own scroll, the one DevPinBack reads, after
  the range holds steady (logged, with whether the two scrolls are the same frame).
- Dev/HealAurasTest.lua EMOTE OnScreen: holder rect, each frame's points by name, parents, guard count.
- Dev/HealAurasTest.lua VpStep: every preview's stage parts shown checked for a spot on screen, 3 levels
  down; fix and guard counts on a short line of their own.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
