# Post-mortem: Black bar with PRD
Date: 2026-12-23. Runs: 12 (budget 3), 6 wasted. Ledger: Tools/tests/frame-shadow.md

## Runs (from the queue's history)
  run 1 q3fb2 frameshadow  | why first | answers: Does any region of the player or target frame, ours or FlareUI's, stay drawn once CineMode has faded it, and which one (name, size, colour, parent ignoring alpha)? Is the Crimson Vanguard row shadow among them? | forever DONE pass=5 fail=2 skip=0  WASTED (test-bug)
  run 2 q7484 frameshadow  | why test-bug | answers: Does any region of the player or target frame, ours or FlareUI's, stay drawn once CineMode has faded it, and which one (name, size, colour, parent ignoring alpha)? Is the Crimson Vanguard row shadow among them? | forever DONE pass=8 fail=4 skip=0
  run 3 q2623 frameshadow  | why new-question | answers: Does changing a shadow setting while the player and target frames are faded leave anything drawn, under them or over their spot? Which setting and value? | forever DONE pass=26 fail=0 skip=0  WASTED (test-bug)
  run 4 q3c39 frameshadow  | why test-bug | answers: With FlareUI off, does changing ufShadow or styleShadow while the player and target frames are faded leave anything drawn under them or over their spot, as the game's look and as Crimson Vanguard? | forever DONE pass=21 fail=0 skip=0
  run 5 q1e47 frameshadow setup prd | why new-question | answers: After the personal resource bars fade in CineMode with the custom border, is any part of the bars (dark backdrop, outline) still drawn, for each border value? | forever STOPPED pass=1 fail=1 skip=0  WASTED (stopped)
  run 6 q27ed frameshadow setup prd | why setup | answers: After the personal resource bars fade in CineMode with the custom border, is any part of the bars (dark backdrop, outline) still drawn, for each border value? | forever DONE pass=11 fail=0 skip=0
  run 7 q5ded frameshadow setup prd gradient | why new-question | answers: Is the dark bar left after the fade the Darker gradient's layer: gone with gradient off, faded with On, left with Darker, on the PRD and on the unit frames? | forever DONE pass=15 fail=0 skip=0
  run 8 q33ff frameshadow setup prd gradient | why confirm | answers: With the fix, does the Darker gradient leave nothing after the fade on the PRD and both unit frames, and does it look as dark up as in q5ded? | forever DONE pass=15 fail=0 skip=0
  run 9 q34a2 frameshadow setup raid | why new-question | answers: Q10: do party/raid frames leave a bar after fading with Darker | forever DONE pass=1 fail=0 skip=1  WASTED (setup)
  run 10 qd077 frameshadow setup raid | why setup | answers: Q10: do party/raid frames leave a bar after fading with Darker | forever DONE pass=1 fail=0 skip=1  WASTED (setup)
  run 11 qd0f1 frameshadow setup raid | why setup | answers: Q10: do party/raid frames leave a bar after fading with Darker | forever DONE pass=6 fail=1 skip=0  WASTED (test-bug)
  run 12 q3a2f frameshadow setup raid | why test-bug | answers: Q10: do party/raid frames leave a bar after fading with Darker | forever DONE pass=6 fail=1 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- Run 1 (q3fb2): counted effective alpha, which is secret on Forever, so 0 even with the frames up: 2 false FAILs.
- Run 3 (q2623): the rectangle scan had one 6000-frame cap shared by all roots, and FlareUI had parked the game frames, so the shadow sweep ran on frames nobody could see.
- Run 5 (q1e47): the PRD step stopped because nameplateShowSelf was 0 on this character; the step never set it.
- Runs 9 and 10 (q34a2, qd077): the raid step needs a group. Run 9 skipped solo (--needs is a note, the queue doesn't enforce it); run 10 asked for a group and the user skipped it.
- Run 11 (qd0f1): in a group, but the party frames never faded: the test unticked five lists and left groupShow (ticked by default for party and raidplayers). It also waited on the holder CompactPartyFrame, which the game never fades.
- Run 12 (q3a2f): the frames did fade (shots clean) but the same holder wait FAILed. 12 runs against a budget of 3; the cause itself was found at run 7 and the fix checked at run 8.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- Reading Frames.lua first (PLACE_SHOW_DEFAULTS 5403, ScanPartyFrames 20358: holders aren't faded, their members are) would have caught runs 11 and 12 without a game run.
- A preflight on the group need: the step could check IsInGroup() at queue time only in game, so the real catch is a prompt (done, run 10) rather than a skip.
- Runs 1 and 3: an offline replay of the Eff chain on a secret alpha, and a look at what FlareUI hides, before the first run.
- Run 5: a probe of the CVars a step needs, in the same run as the probe of the frames.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Dev/FrameShadowTest.lua:27 LISTS now includes groupShow, cityShow, worldShow (run 11).
- Dev/FrameShadowTest.lua:512 RaidRoots fades the party members, not the holder (run 12; not run in game yet).
- Dev/FrameShadowTest.lua:545 the raid step waits for a group with r:WaitFor instead of skipping (run 10).
- Dev/FrameShadowTest.lua PrdStep: sets nameplateShowSelf and puts it back (run 5).
- NOT made: a queue check that refuses a test whose needs name a group or a target, and a kit helper for "a holder whose members fade". Tools/testqueue.py and .claude/skills/test/SKILL.md have uncommitted edits from other sessions, so I did not touch them. It would need: testqueue.py add reading a test's `needs` flag (group) and asking for --needs to match, and a line in the test skill: read how Frames.lua fades a row's frames before choosing roots.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
