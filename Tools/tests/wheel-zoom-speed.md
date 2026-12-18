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

## Runs q1e24 and q374a (2026-12-18, Forever): wider ranges
q1e24 (wheelspeed, 1 pass): the game takes cameraDistanceRateMult 1, 3, 5, 8, 12 (read back exact). Bubble 90% arrival of
the game's own 3 yd: 0.42 s at 1, 0.12 at 3, 0.12 at 5, 0.11 at 8 and 12: no gain past 3. Ours (3 yd notch): 0.32 s at 1,
0.21 s at 3 to 12 (the 0.15 s glide bounds it). Rule forever.camera.distance-rate-mult-saturates-at-3.
So Camera speed's top is 5 (room past 3), a saved value past 12 is held to 12 in Core.lua.
q374a (wheeltab, 21 pass, 1 fail, errors +0): every slider runs 0 to its top (Each notch 10, Glide 1, Camera speed 5, Extra 10),
reads Off at 0; Each notch Off moved +1.00 yd. The one fail is "your scroll": no scroll was made (0 notches), not the change.
Not known: longer notches at rate over 3, rates past 12, retail.

Run q0316 (wheeltab again, 22 pass, 0 fail, errors +0): the real scroll passed, 3 notches 59 and 34 ms apart, 7.00 yd in as wanted (1, then 1+2, 1+2). q374a's fail was only that no one scrolled.
