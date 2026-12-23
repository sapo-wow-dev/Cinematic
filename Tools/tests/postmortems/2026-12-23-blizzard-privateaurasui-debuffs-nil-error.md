# Post-mortem: Blizzard_PrivateAurasUI debuffs nil error
Date: 2026-12-23. Runs: 6 (budget 3), 2 wasted. Ledger: Tools/tests/privateauras.md

## Runs (from the queue's history)
  run 1 q021e privateauras fighton hold fightoff unhold | why new-question | answers: Q3: Frames.lua raid aura switches cause the errors? (errors with takes>0 = switching; errors with 0 held-off = not ours) | forever STOPPED pass=0 fail=0 skip=0  WASTED (stopped)
  run 2 qdd2a privateauras lab1 lab2 lab3 lab4 lab5 lab6 lab7 lab8 | why new-question | answers: Q1/Q2 reopened: which left-state makes the next login error (CineMode ON vs OFF, switching held, Visions+Cameras off, Style+Atmosphere+QoL off); repeat check arms 6 and 7 | forever DONE pass=7 fail=0 skip=0
  run 3 qddf7 privateauras cv1 cv2 cv3 cv4 cv5 | why new-question | answers: run 7 follow-up: setting at 0 at the Reload vs CineMode state vs login switching (ON as it comes / ON sets let go / OFF sets forced / ON again) | forever DONE pass=4 fail=0 skip=0
  run 4 q32cc privateauras cv1 cv2 cv3 cv4 cv5 | why next-build | answers: does the C_UI.Reload hook run before the logout and make the next login clean (cv1, cv3, cv4 = 0 errors with the setting at 0 when Reload is clicked) | forever DONE pass=4 fail=0 skip=0
  run 5 q65cf privateauras cv1 cv2 | why new-question | answers: why raidFramesDisplayBuffs stayed 0 after the C_UI.Reload let-go (the fix's own log line: before -> after, and whether it was on) | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 6 qf423 privateauras cv1 cv2 cv3 cv4 cv5 | why test-bug | answers: Q-fix: does the C_UI.Reload hook leave raidFramesDisplayBuffs at 1 from a clean start, with 0 errors | forever DONE pass=4 fail=0 skip=0

## What went wrong
- Run 1 (fight steps) was stopped: the user said the errors come in a group with no fight, so the fight hypothesis was dead before it ran.
- Run 5 (q65cf) added a log line to find out why the let-go left Buffs at 0, but the game was already in a stuck state (0, saved as the player's own value), so it could not answer. The test never looked at where it started.
- Runs 2 to 4 were real answers (the left state, then the setting at the reload, then the fix), each raising the next question.

## What would have caught it before the run
- Run 5: logging the raid settings and the addon's saved values at the start of the first arm (the "cv start" line). The fix's first confirm run (run 4) already read Buffs 0 at every login; that was the sign the start state was poisoned, and it was read as a fix regression.
- Run 1: asking the user when the errors happen (group, fight or not) before queueing a fight test.

## Changes made because of it
- Dev/PrivateAurasTest.lua:246: the cv steps log the raid settings and saved values on entry, then reset both settings to 1 and clear the saved values, so a run never starts from a left-over 0.
- Tools/engine/rules/ui-frames.lua:3288: rule forever.privateauras.api-closed-and-reload-teardown (the private aura API is closed to addons; a raid setting written at PLAYER_LOGOUT breaks the next login; the write at the reload call works).
- Frames.lua:20283: ns.RaidAuraReload, the fix itself; Tools/errors/known.lua entry privateaurasui-container-not-initialized now "fixed" with its root.
- No queue or skill change made. What it would need: a kit-wide preflight that logs every CVar a test's feature touches and its saved copy on entry (a generic version of the cv start line). Not built: one test showed the need.

## Cause
test-bug (run 5), new-question (runs 2 to 4)
cause: test-bug
