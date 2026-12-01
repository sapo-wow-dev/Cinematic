# Cameras: camera scripts' turn speed kept in the game's range (fix card)
Fix: the AFK camera's turn handing over to its slow drift wrote cameraYawMoveSpeed up to ~1000 (more with a fast
turn); the game refuses anything past 360 ("Value out of range (0.100000 - 360.000000)" in the console), so the
drift's start went at the last speed the game took, not the one counted.
Found by: player case (the simprobe dev test, Forever 2026-11-30: x116 "Value out of range" in 2 minutes of the
AFK camera; offline, the AFK script played 2 minutes wrote 90 of its 265 speeds past 360, up to 1024)
Code: Camera/CameraScripts.lua: Begin (the handed-over move), StepMove, movers.*.most
Clients: both
Base: 8a8a9ef

## Before / after
- Before: with the AFK camera's Drift on (the default), each turn flowing into the drift sent speed settings past
  360 for a few seconds; the game refused them (a console line each) and turned at whatever it had, so the drift's
  first seconds went at the wrong speed and the script's count of how far it had turned drifted from the camera.
- After: the slower move taking over raises its share so the speed it starts at fits under 360; no setting past
  360 is sent. The sweep and drift look the same, and the count matches the camera.

## Who relies on the old behavior
(`python -I Tools/audit.py refs MIN_SETTING cameraYawMoveSpeed`, read every hit.)
- Players: nothing saved changes. Every script's turn and tilt goes through this mover (the built-in scenes, yours).
- Other features: none read the share or the sent speed outside this file.
- Other addons: none.
- Tests that encode it: engine rule forever.moveview.low-speed-coarse (a share sized so the CVar ramps over ~1-180 is smooth;
  oversized, only 1-12, it jumps): the raised share here only applies while the speed would pass 360, so the
  drift ramps 360 -> ~60, inside that rule's smooth range. No offline check expected values past 360.

## States (the matrix)
The AFK script's Drift on/off, its turn speed slow (6, the default) or fast (30), its drift slow (1, the default)
or fast (4), on both clients. Every combination is a cell; every cell is pinned in the test.
Test: Tools/offline/scriptspeedmatrix.lua forever
Test: Tools/offline/scriptspeedmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| script-speed-range | drift=on turn=slow driftSpeed=slow | * | in range |
| script-speed-range | drift=on turn=fast | * | in range |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: everyone with the AFK camera (Drift on by default) sees its drift start at the right speed. Not known: the
range of cameraPitchMoveSpeed (the same 360 cap is used for tilts; no tilt write past it was seen). Not proven
offline: how the real camera looks over the handover (the in-game AFK camera; a later simprobe run's console count
of "Value out of range" should be 0).
