# Vitals Vision Breath: a secret timer name or paused flag never compared (fix card)
Fix: the breath timer read at a reload compared its name plain, and the paused flag was compared at start and pause: secrets error there
Found by: checkup 2026-12-11 (8e048f13..b8ef32a2); 04c44995 guarded the events' name only
Code: Atmosphere/BreathVision.lua: ReadRunning, Keep, the MIRROR_TIMER_PAUSE branch
Clients: both
Base: dd5cb7da

## Before / after
- Before: should the game hand GetMirrorTimerInfo's name as a secret, a /reload under water errored at PLAYER_ENTERING_WORLD (name == BREATH) and the effect didn't pick the timer up; a secret paused flag errored at the start or pause (paused ~= 0).
- After: a secret name is taken as breath (as the events already take it); a secret paused flag reads running at the start and leaves the paused state as it was at a pause.

## Who relies on the old behavior
- Players: none: no secret seen yet on either client; plain names and flags read the same as before.
- Other features: ns.BreathVisionState (Dev tests), the effect's Update (reads breath.paused).
- Other addons: none.
- Tests that encode it: Tools/offline/breathnamematrix.lua (events, by name): unchanged; Tools/offline/breathvision.lua: unchanged.

## States (the matrix)
The first timer's name at the reload (breath, fatigue, secret), its paused flag then (0, 1, secret), a pause's flag after (0, 1, secret); client.
Test: Tools/offline/breathreadmatrix.lua forever
Test: Tools/offline/breathreadmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| breath-read | name=secret | none, then none | * |
| breath-read | name=breath atload=secret | * | * |
| breath-read | name=breath atload=0 pause=secret | kept running, then paused | kept running, then running |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: plain values take the same branches as before (pinned). Not proven offline: a real secret's compare erroring (a secret here is a plain table); in game no secret name or flag has been seen yet.
