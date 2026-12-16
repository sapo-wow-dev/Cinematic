# Post-mortem: Uncovered frames: PRD power bar, LB prompt in group, retail
Date: 2026-12-16. Runs: 5 (budget 3), 4 wasted. Ledger: Tools/tests/uncovered-frames.md

## Runs (from the queue's history)
  run 1 qc43b uncoveredcheck rowsfade real lbprompt | why new-question | answers: LB prompt on screen in a group: faded by its row with Players hidden (incl. In a group tick), back up on Always; PRD power bar no longer listed (held by its row) | forever DONE pass=19 fail=0 skip=1  WASTED (setup)
  run 2 q6737 uncoveredcheck lbprompt | why setup | answers: LB prompt on screen in a group: faded by its row with Players hidden (incl. In a group tick), back up on Always | forever DONE pass=0 fail=2 skip=0  WASTED (setup)
  run 3 q2957 uncoveredcheck lbprompt | why setup | answers: LB prompt on screen in a group: faded by its row with Players hidden (incl. In a group tick), back up on Always | forever STOPPED pass=0 fail=0 skip=0  WASTED (stopped)
  run 4 qd46c uncoveredcheck lbprompt | why setup | answers: LB prompt on screen in a group: faded by its row with Players hidden (incl. In a group tick), back up on Always | forever STOPPED pass=0 fail=0 skip=0  WASTED (stopped)
  run 5 q9cb2 uncoveredcheck lbprompt | why setup | answers: LB prompt on screen in a group: faded by its row with Players hidden (its group, battleground and instance ticks too), back up on Always | forever DONE pass=5 fail=0 skip=0

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- qc43b: run solo: --needs said a party, but nothing holds a step that needs a group, so lbprompt skipped.
- q6737: in a battleground, a dev test's chat listener (Dev/DrunkCamTest.lua, another session's) compared a
  secret system line; the error guard stopped Cinematic and CineMode never came on. Not this test's code.
- q2957: another session's uncommitted Support/Polestar.lua errored at load (ns.LeaveAlone before Frames.lua).
- qd46c: started with the gamepad UI off; the battleground ended before it was turned on.
- Would also have failed in a battleground had it run: the step only unticked Players' In a group tick, and its
  Battlegrounds tick (on to start with) kept the prompt up. Caught offline before q9cb2.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- The battleground tick: an offline replay of the step in each kind of group (party, battleground), reading
  Frames.lua PLACE_SHOW_DEFAULTS first. Now uncoveredlbkit.lua bg.
- The solo run: a step that needs a group asking for one (a wait with "Join a group") instead of a SKIP.
- The two load/guard errors: other sessions' uncommitted files; a load check per Support file's top-level calls
  against its .toc position would have caught Polestar offline (note left for its owner).

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Dev/UncoveredTest.lua (PLACES and the lbprompt step): Players unticked in groupShow, bgShow and instanceShow.
- Tools/offline/uncoveredlbkit.lua: the real lbprompt step replayed offline, modes good / bg / solo / stuck.
- Not made: holding a group-needing step until you join (a kit change, every group test); and a Support load-order
  check (Tools/uncovered.py's .toc load check doesn't cover top-level calls). Both left as follow-ups.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: setup
