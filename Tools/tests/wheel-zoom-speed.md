# Wheel Zoom speed (B89, 2026-12-18)

Runs: q3c31 (cut off by a /reload, nothing ran), q0612 (wheelspeed, DONE), qbb01 (movespeed, DONE but its stop was wrong).

## Reevaluation before run 4
- Broke: movespeed called only MoveViewOutStop; DynamicCam's own stop sets both speeds to 0 first (LibCamera.lua:186), so every MoveView trace after the first ran to the farthest zoom (+9 yd from 6) and GetCameraZoom read the end value at once.
- Unknown: whether MoveViewOutStart/InStart with a real stop makes the camera arrive sooner than CameraZoomOut (bubble height at rate 1); whether DynamicCam's OutQuad shape (2 yd over 0.1 s) lands on its 2 yd; whether GetCameraZoom follows the camera when MoveView drives it (trace 1 of qbb01 moved 9 frames, the rest 1); the camera's time for a 1 yd notch and a fast scroll at rate 3 (the rate halved the game's own 1 yd, 0.31 s to 0.16 s).
- Covers: movespeed now halts the DynamicCam way and logs the bubble for six traces (rate 1 and 3) and GetCameraZoom for five; it can't tell the player's wheel gaps (asked in the reply).

## Run qb3e1 (2026-12-18, Forever, shoulderpage wheeltab): Camera speed built
17 pass, 0 fail, errors +0. The slider is on the tab (5 of 5 settings, nothing over them). Camera speed 1: the rate
never touched. Camera speed 3: the rate was 3 while the notch glided, the player's 1 back 1.3 s after, nothing left
held (ns.db.heldSpeeds empty). Not run: rate 4, retail, the right HOLD (0.5 s, a guess), the bubble arrival time with
the real slider (the wheelspeed runs measured the CVar itself).
