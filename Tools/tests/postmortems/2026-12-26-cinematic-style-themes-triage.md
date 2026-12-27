# Post-mortem: Cinematic style themes triage
Date: 2026-12-26. Runs: 12 (budget 3), 1 wasted. Ledger: Tools/tests/honor-art.md, Tools/tests/themes2-page.md

## Runs (from the queue's history)
  run 1 q427f themestwo  | why first | answers: Q1 crests draw, Q2 other art draws, Q3 behind the portrait, Q4 centered and sized, Q5 name strip | forever DONE pass=15 fail=1 skip=0; retail DONE pass=15 fail=1 skip=0
  run 2 q30d7 themestwo  | why next-build | answers: Q6: the page opens, picks, tunes, resets and clears on the real player frame | forever DONE pass=6 fail=4 skip=0; retail DONE pass=6 fail=4 skip=0
  run 3 qddf0 honorart  | why next-build | answers: Q1 to Q5 of honor-art.md: each piece draws, its atlas names, masks on the steel corners, seams, layers and tints | forever DONE pass=12 fail=0 skip=0; retail DONE pass=12 fail=0 skip=0
  run 4 q5469 themestwo honor page | why next-build | answers: Q8 look on the real frame, Q9 bar fill gray on both, Q10 low health seen, Q11 None gives the frame back, Q12 tile and Dev list line | forever DONE pass=13 fail=2 skip=0; retail DONE pass=13 fail=2 skip=0
  run 5 qcbb5 themestwo honor others editmode | why next-build | answers: Q11 click area back, Q13 look of target pet party, Q14 bands, Q15 real frames, Q16 None brings them back | forever DONE pass=14 fail=0 skip=0; retail DONE pass=7 fail=0 skip=0
  run 6 q0e6c themestwo bar | why next-build | answers: Q19 look, Q20 game's parts gone and back, Q21 a held button, Q22 nothing of the bar touched that could block a button | forever DONE pass=5 fail=1 skip=0
  run 7 q601d themestwo honor page | why next-build | answers: Q23 one piece in the game's place and size, Q24 fades as one picture, Q25 the third bar's place | forever DONE pass=16 fail=0 skip=0
  run 8 q4162 themestwo honor | why new-question | answers: Q26 an even fade at 50%, 20% and nothing left at 0, the leaves cut clean, bars filling their boxes | forever DONE pass=5 fail=0 skip=0
  run 9 q1770 themestwo honor others editmode | why next-build | answers: Q27 your bars in full color, Q28 target, pet and party match the game's frames, Q29 elite dragon and small mob, Q30 the real target and pet | forever DONE pass=17 fail=0 skip=0
  run 10 q8349 themestwo honor others | why missed-state | answers: Q28 the band in its cell, the pet's bars red and blue; Q29 a small mob; Q31 nothing shows through the level circles | forever DONE pass=9 fail=0 skip=0
  run 11 q55d1 themestwo editmode small panels | why next-build | answers: Q32 target of target and party pet; Q33 the real focus, target, pet and party; Q34 steel and red on every panel; Q35 bags, a window and a tooltip as they open; Q36 None gives every color back | forever STOPPED pass=18 fail=1 skip=0  WASTED (stopped)
  run 12 q8ab2 themestwo small panels | why test-bug | answers: Q32 the party pet's bar in its box; Q34 steel and red on every panel; Q35 bags, a window and a tooltip as they open; Q36 None gives every color back | forever DONE pass=7 fail=0 skip=0

## What went wrong
One theme built piece by piece, a run per piece the user picked: 8 of the 12 were the next build, not a retest.
Runs 7 to 9: the first player frame was our own shape beside the game's; the user saw it ("disjointed"), and it was rebuilt on the game's frame.
Run 8: the bars didn't fade with the frame; the user saw it, no step had faded it.
Run 10: the name band and the pet's bars were off on frames run 9 had not zoomed in on.
Run 11 (wasted): the new panels step called tostring on a call that gives nothing; it had never been run offline.
Run 12: the same step opened the character window from code, a fixed error the commit check knows. The run still answered all.

## What would have caught it before the run
Run 11: running the step on stand-ins. Run 12: Tools/errors/errors.py check, which ran only at commit.
Runs 7 to 9: a mock over the game's own frame before the first build.

## Changes made because of it
Tools/testqueue.py:477: add refuses a test that does what a known error says never to do (own selftest); Tools/errors/errors.py:134 takes a file list.
Tools/offline/themestwo.lua:450: the panels step runs through offline, both clients.
Dev/ThemesTwoTest.lua: the honor, others and small steps shoot their frames faded (since run 8).

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
