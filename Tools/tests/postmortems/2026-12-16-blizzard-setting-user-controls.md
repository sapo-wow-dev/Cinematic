# Post-mortem: Blizzard setting user controls
Date: 2026-12-16. Runs: 4 (budget 3), 1 wasted. Ledger: Tools/tests/respectedit.md

## Runs (from the queue's history)
  run 1 qa28b respectedit  | why first | answers: Q3 controls shown with nothing over them; Q4 real click in CineMode flips yours, ours stays; Q5 dropdown words follow the five choices; Q6 page repaints after a held write | forever DONE pass=0 fail=2 skip=0  WASTED (test-bug)
  run 2 q0583 respectedit  | why test-bug | answers: Q3 controls shown with nothing over them; Q4 real click in CineMode flips yours, ours stays; Q5 dropdown words follow the five choices; Q6 page repaints after a held write | forever DONE pass=71 fail=1 skip=0
  run 3 q0d04 respectedit  | why next-build | answers: Q4 why a held Enemy nameplates box writes live (kept as yours or no holder under that name) | forever DONE pass=72 fail=0 skip=0
  run 4 q83a4 respectedit  | why next-build | answers: Q4 Enemy nameplates box stays held and saves yours like the others | forever DONE pass=71 fail=1 skip=0

## What went wrong
- Run 1: the test checked `ns.follow.edits` before opening the tab, but the Nameplates page is built lazily on first open, so both steps failed before they looked at anything. Wasted.
- Runs 2-4: one box (Enemy nameplates) came back "held, then let go" in all three. I took it for a defect in how the click saved yours (run 2 FAIL), spent run 3 logging the holder, then run 4 testing a fix for it. The cause was in the addon's main log the whole time: at the click, "nameplateShowEnemies back to 0" and the other enemy settings, Cinematic's own follow logic letting the whole enemy set go because the game's Enemy nameplates was now off. That is by design. I only read the test's own log until run 4, and never the main log (`read_log.py log forever`) around the click.

## What would have caught it before the run
- Reading the main log's `cvar:` lines at the click time in run 2, which is one command. Run 2's FAIL named the exact cvar and second.
- Reading the follow logic (Plates/FollowGame.lua's held-back rows, Core.lua's set release) before calling a release a defect, and before writing a FAIL for an outcome whose cause I had not read.
- For run 1: any offline pass through the kit with the page not yet built (the stand-in builds nothing lazily, so it could not show it).

## Changes made because of it
- Dev/RespectEditTest.lua:65 logs, before each click, whether the setting is held, kept as yours, and which set holds it, so the next "held then gone" box names its holder in one run.
- Dev/RespectEditTest.lua:81 accepts a released enemy set as the designed outcome, with the cause and the log line that proved it in its comment; the click-back check keeps proving yours is restored.
- Tools/offline/followgameedit.lua:68 pins that a held setting is still held after a click (the plain playerWins kind the Enemy hold is).
- Plates/FollowGame.lua:470 (WriteYours): a held setting saves yours without a live write; found while chasing this, harmless, not the cause.
- Not done, and what it would need: `wait` and `read_log.py <key>` print only the test's own log. Printing the addon's main-log lines from the test window (the `cvar:` ones) under a FAIL would have shown the cause in run 2. That is a change to Tools/testqueue.py and .claude/skills/test/read_log.py; I left it for the retro to weigh.

## Cause
cause: missed-state
