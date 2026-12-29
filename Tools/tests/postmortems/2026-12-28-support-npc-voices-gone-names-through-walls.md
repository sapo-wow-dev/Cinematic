# Post-mortem: Support: NPC voices gone, names through walls
Date: 2026-12-28. Runs: 5 (budget 3), 2 wasted. Ledger: Tools/tests/npc-voice.md, Tools/tests/player-names-look.md

## Runs (from the queue's history)
  run 1 q5682 npcvoice  | why first | answers: Q2 do NPCs speak with CineMode on, Q3 does a talk write a sound setting or stop or mute a sound | forever DONE pass=2 fail=0 skip=1
  run 2 q2a54 playernames  | why new-question | answers: Q2 who has another color, Q3 does a longer nameplate distance help, Q5 one size at Far names 100%, Q6 sizes with Name Style off | forever DONE pass=3 fail=0 skip=0
  run 3 qf0d9 playernames  | why next-build | answers: Q7 the game's names gone with the switch on, ours still drawn, back with CineMode or the switch off | forever STOPPED pass=0 fail=0 skip=0  WASTED (stopped)
  run 4 q51d1 playernames  | why test-bug | answers: Q7 the game's names off with the switch on and back with CineMode or the switch off; the switch on + More covers nothing; in a crowd the blue names go and ours stay | forever STOPPED pass=3 fail=1 skip=0  WASTED (stopped)
  run 5 qf6d4 playernames  | why test-bug | answers: Q7 the game's names off with the switch on and back with CineMode or the switch off; the switch covers nothing; in a crowd the blue names go and ours stay | forever DONE pass=16 fail=0 skip=0

## What went wrong
- Run 3 (qf0d9): every check sat behind a wait for a city crowd; the character was in Elwynn. Only the look needed players.
- Run 4 (q51d1): r:Overlaps got a label's words, not its frame: a Lua error, with the last step never reached.

## What would have caught it before the run
The tryout, for both: the step was marked gameOnly out of habit, so it was never played offline ("nothing in this run
could be judged offline" was printed, and queued anyway). Without the mark it plays 14 checks offline, clicks included.
r:Overlaps also returned early offline, before it touched the bad argument.

## Changes made because of it
- Dev/TestKit.lua, Run:Overlaps: words given for a frame are an error before the offline way out.
- Dev/PartyNameColorTest.lua: "hide" needs no crowd and has no gameOnly; only "street" does.
- .claude/skills/test/SKILL.md, the offline tryout: gameOnly only after the step was tried without it, and what needs
  the world goes in its own last step.

## Cause
cause: test-bug
