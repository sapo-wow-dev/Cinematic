# Post-mortem: Cine why addon support automation
Date: 2026-12-16. Runs: 6 (budget 3), 2 wasted. Ledger: Tools/tests/why-changes.md, Tools/tests/why-upgrades.md

## Runs (from the queue's history)
  run 1 q2594 whytest upgrades | why first | answers: Does the Why window show the new top line, five chips beside Sort, Comes back lines, Show it with Undo, the alias search and the short report in the real game? | forever DONE pass=0 fail=1 skip=0  WASTED (test-bug)
  run 2 qdadd whytest upgrades | why test-bug | answers: Do the five chips now end before Sort, and does a Comes back line draw inside its row? | forever DONE pass=1 fail=0 skip=0
  run 3 q5e09 whytest upgrades | why missed-state | answers: Is the row no longer HIDDEN 1.5 s after Show it ticks Always? | forever DONE pass=0 fail=1 skip=0
  run 4 q4c41 whytest upgrades | why next-build | answers: Why the Pet frame row still says HIDDEN 1.5 s after Show it ticks Always: what the frames pass decides for it (target, row, follows, alpha) in each note after the click | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 5 q2cda whytest upgrades | why test-bug | answers: Does the Show it row's status leave HIDDEN within 1.5 s when its frame is on screen (q5e09 said it didn't; q4c41's Pet frame had no pet and proved nothing) | forever DONE pass=0 fail=1 skip=0
  run 6 qe7d0 whytest upgrades | why new-question | answers: Which entry of Action bar 1's row the list reads at the check (the picked one or another), and each entry's note target after Show it | forever DONE pass=1 fail=0 skip=0

## What went wrong
Run 1 (q2594, wasted, test-bug): the step's own first draft: chips overlapped Sort, the temp tick for Comes back was missing, a refused call read as a fight, and the report header took no window view. All four were found by the run, none offline, because the offline stand-in can't draw.
Run 3 (q5e09, avoidable): I queued a fix (ns.BumpSettings in Show it) for a cause I had only guessed (the fights' tick cache, then the settings stamp), with no probe first. The run failed the same way; the commit message still names the wrong cause.
Run 4 (q4c41, wasted, test-bug): the probe step picked the Pet frame, which had no pet. Its row read NOT ON SCREEN, so the status check passed without being able to fail.
Run 5 (q2cda): reproduced the lag on Action bar 1 and found the Comes back check too strict (it wanted exactly "BGs & arenas" on a row ticked on three places).
Run 6 (qe7d0): picked the Pet frame again, this time with a pet out: every part passed and the entry the list read was the picked one. It did not explain q2cda; the lag on a multi-entry row is still not known.
Also: I queued run 4 with the wrong feature's ledger (why-changes.md) and the queue accepted it; and I forgot the background wait on run 6 until the user asked.

## What would have caught it before the run
Run 3: a probe step first (what the pass decided for the row), before any fix: the same step later showed the pass was right all along. Run 4: reading the row's frame state before choosing it; the log of q2cda/qe7d0 shows the frame-shown line a test can print. Run 1: nothing offline for the drawn parts; the offline harness can't place frames. The two-frames-one-row case could have been an offline check from the start (Tools/offline/whyupgrades.lua, last section), which shows how the list picks a row's entry but not what the game does.

## Changes made because of it
- Dev/WhyTest.lua:488-490: the Show it row must have a frame the game shows (a Pet frame with no pet can't prove a lag away).
- Dev/WhyTest.lua:538: `status` passes only for shown, partly or game, so "not on screen" no longer counts.
- Dev/WhyTest.lua:149-170 (ProbeOn): a probe on ns.WhyNote logging every entry on the row, put back after the click and in finish(); Dev/WhyTest.lua:481 accepts a Comes back line that starts with the ticked place.
- Tools/offline/whyupgrades.lua (last section): a row with two frames, one noted 0 and one noted 1, reads the first.
Not changed: the queue accepts any ledger path (run 4 named another feature's); a check that the ledger file matches the test would need agreed names between tests and ledgers, so it is left for the retro.

## Cause
cause: test-bug
(main cause of the wasted runs; run 3 was missed-state: a fix guessed without a probe.)
