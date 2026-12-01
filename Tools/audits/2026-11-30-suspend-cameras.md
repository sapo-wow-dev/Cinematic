# Cameras: no camera script or Shoulder Cam while Cinematic is stopped for the session (fix card)
Fix: a safety stop (/cine panic, an error that kept repeating, a dev test pausing it) said it put everything back,
but camera scripts still started by their triggers (the AFK camera) and drove the camera, and Shoulder Cam kept
its offset and went on writing it.
Found by: player case (the simprobe dev test, Forever 2026-11-30: paused 18:49, the AFK camera started 18:54:15,
Shoulder Cam moved test_cameraOverShoulder 1.85 -> 0 and back 18:54:25-18:56:59)
Code: Camera/CameraScripts.lua: Start, ns.PlayCameraScript, a safety-stop clear (ns.OnSafetyStop);
Camera/ShoulderCam.lua: ShoulderOn, ns.ShoulderCamDemoBlocked, a safety-stop clear; Core.lua: ns.Resume
Clients: both
Base: 8a8a9ef

## Before / after
- Before: after a safety stop, Cinematic's camera scripts still started when their trigger came (going AFK, sitting,
  a Hearthstone cast...) and a script already playing went on; Shoulder Cam stayed over your shoulder, its camera
  settings (Keep Character Centered off, the offset) held, and it went on easing the offset in and out.
- After: the stop ends a playing script where it is and gives Shoulder Cam's settings back (it counts as off);
  while stopped no script starts (Run on its page or /cine orbit says Cinematic is stopped) and Shoulder Cam writes
  nothing (its See it first test says so too). /cine resume turns Shoulder Cam on again; a script starts again when
  its trigger next comes (a script played by hand isn't played again).

## Who relies on the old behavior
(`python -I Tools/audit.py refs ApplyShoulderCam OnSafetyStop ShoulderCamDemoBlocked`, read every hit.)
- Players: no saved setting changes. shoulderCamYours is emptied as the settings are given back (as turning
  Shoulder Cam off does) and filled again on /cine resume.
- Other features: ChatCam.lua and QuestCam.lua already check ns.IsSuspended(); this brings scripts and Shoulder Cam
  in line. Support/DynamicCam.lua calls ApplyShoulderCam (yield): unchanged, ShoulderOn was already false there.
- Other addons: none.
- Tests that encode it: Dev/NameScaleTest.lua turns Shoulder Cam off itself before pausing (works the same);
  Dev/SimProbeTest.lua (run 2) fails a step on any setting written by something else while paused: this fix is
  what lets it pass. No offline check, ledger or engine rule expected the old behavior.

## States (the matrix)
The part (a camera script, Shoulder Cam), Cinematic running / stopped / stopped then resumed, and the part turned on
before the stop or after it, on both clients. Every combination is a cell; every cell is pinned in the test.
Test: Tools/offline/suspendcamsmatrix.lua forever
Test: Tools/offline/suspendcamsmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| suspend-cameras | part=script state=stopped | on | off |
| suspend-cameras | part=script state=resumed | on | off |
| suspend-cameras | part=shoulder state=stopped | on | off |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players after a safety stop or /cine panic (rare) notice, and what they get is what the stop already said.
Pinned: running cells unchanged (scripts play, Shoulder Cam holds), Shoulder Cam back after resume. Not proven
offline: a script started by its trigger (the matrix plays one by hand; both go through Start), the real camera
easing back as Shoulder Cam lets go, and gamepad mode on Forever (Shoulder Cam paused anyway): the in-game step
/cine debug overlayguard cameras.
