# Camera director asleep through a fight's end: the Calm Timer counted from the end (fix card)
Fix: the director went to sleep in a fight (a camera started by hand ended, nothing picked on the Cameras page) having seen the fight (ns.decideFightSeen); asleep it didn't hear the fight's end, so its next decision, whenever it woke, stamped the end then (8fbe5d45), and cameras with Wait for the Calm Timer waited a whole Calm Timer from that wake, however long ago the fight ended
Found by: checkup 2026-12-09 (Tools/checkups.md, v2.1.45..9ec7bfbb; 8fbe5d45)
Code: Camera/Director.lua: ASLEEP_EVENTS, the frame's OnEvent (asleep branch); Camera/Camera.lua ns.DecideScene's stamp unchanged
Clients: both
Base: 13e61849

## Before / after
- Before: nothing picked on the Cameras page, a camera started by hand ends in a fight, the fight ends; a camera with Wait for the Calm Timer started by hand later (even minutes later) waits the whole Calm Timer from that moment.
- After: asleep, the director hears PLAYER_REGEN_ENABLED and decides once a frame later, only when it saw that fight: the end is stamped at the end, so the camera waits what's left of the Calm Timer, or not at all once it's run out. Awake, nothing changes.

## Who relies on the old behavior
(`python -I Tools/audit.py refs decideFightSeen ASLEEP_EVENTS CombatWaitOver lastCombatAt`, every hit read.)
- Players: only those with nothing picked on the Cameras page who start a camera by hand (key, wheel, Test button, a script) and fight with it on.
- Other features: AsleepDecide is the asleep events' decision already (death and coming back); the extra event is registered only while running and asleep, as those are. ns.OnCalmEnd's min() and the stamp in ns.DecideScene are unchanged.
- Tests that encode it: none before this (camerarestmatrix, directorscript, inertframesmatrix, scriptwatchermatrix unchanged; scriptwatchermatrix retail's "settled" FAIL is on the base too).
- Not covered: a director asleep before the fight began (never saw it) still stamps nothing: unchanged, as before 8fbe5d45.

## States (the matrix)
Nothing picked, a hand camera keeping the director awake; in the fight it ends (asleep) or not (awake); 20 s fight; woken by a hand camera 2 s or 30 s after the end; Calm Timer 10 s; both clients. The director stepped only while awake (asleep, the orbit sleeps too); the stand-in's C_Timer.After run on the next frame.
Test: Tools/offline/directorfightmatrix.lua forever
Test: Tools/offline/directorfightmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| director-fight | inFight=asleep woken=2s | waits 10s | waits 8s |
| director-fight | inFight=asleep woken=30s | waits 10s | free |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one event registered while the director sleeps, one decision per fight end it slept in (none otherwise: the flag is read first). Not proven offline: the game's PLAYER_REGEN_ENABLED reaching the asleep frame (Tools/tests/camera-director.md Q1).
