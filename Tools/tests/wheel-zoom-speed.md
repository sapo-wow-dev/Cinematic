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

## Retail report (2026-12-20): Camera speed 5 looks like Off (two clips, DynamicCam far quicker)
Open: Q1 does cameraDistanceRateMult speed up a 15 yd zoom on retail, and past 3? Q2 does cameraZoomSpeed 50 add to it?
Q3 our quick notches at Camera speed 5 on retail: how long to arrive?
Known: Forever, 3 yd only: no gain past 3 (rule forever.camera.distance-rate-mult-saturates-at-3).
Plan: rate helps on a long zoom -> the cause is elsewhere (their Wheel Zoom not armed: DynamicCam loaded, tab or Shoulder Cam off);
it doesn't and speed 50 does -> Camera speed also holds cameraZoomSpeed; neither -> our own zoom drive (MoveView), probed next.
Run 1 (longzoom, qd322, Forever + retail, 2026-12-20): Q1 YES up to 3, none past 3, both clients (rule camera.distance-rate-mult-long-zoom-gain-ends-at-3).
Q2 little: speed 50 helps rate 5 out a bit, not in. Q3 0.34 s (retail) / 0.38 s (Forever) to 90%, quicker than the game at rate 1.
So where Wheel Zoom is armed, 5 is as quick as DynamicCam's zoom-in clip (about 0.5 s) and the same as 3. The clip's 2.3 s ease is not that.
Still open (not testable here): was the player's Wheel Zoom armed (DynamicCam loaded sets ns.zoomBypass, Core.lua:5339, and nothing says so on the tab)?
Next: ask the player for /cine log (addons loaded, wheelZoomRate, the tab).

## Reevaluation before run 4
- Broke: run 3 (qbc91) assumed DynamicCam was loaded on the Forever character; its context line said addons 1: CinematicDev. The step ran with it off and answered nothing new (same numbers as qd322). The test never checked, and "needs: DynamicCam ON" was only words.
- Unknown: with DynamicCam loaded, is Wheel Zoom armed (code says no: ShoulderCam.lua:59 then :4325) and how fast do 5 quick notches arrive on its Reactive Zoom (reads 2 to 4.5 yards, 0.1 s, MouseZoom.lua:208). Also Reactive Zoom off in DynamicCam, same notches (its plain zoom +1 yard). Whether the tab's sliders still look live (code: yes, Core.lua:2238-2252). Retail with DynamicCam: not installed here.
- Covers: new test wheelzoomdc lists addons = { "DynamicCam" }: the kit turns it on itself and stops when it can't. Its one step is longzoom (logs armed, zoomBypass, the notches' timing). Reactive Zoom off and retail are not covered: Reactive Zoom off needs DynamicCam's own setting set by code (next run, if this one shows the notches matter); retail has no DynamicCam here.

Run 4 (wheelzoomdc, q1e7e, Forever, DynamicCam really loaded: addons 2): Wheel Zoom armed false, ns.zoomBypass true (proven).
5 quick notches of 3 at Camera speed 5 reached 90% in 1.03 s, last move 1.49 s: the same as the game's own at rate 1 (0.98 s, 1.42 s), against 0.36 s with DynamicCam off (qbc91). So with DynamicCam loaded Camera speed 5 does nothing, as the player says.
Not shown: DynamicCam's own wheel zoom. The test's notch passes 3 yards, not the wheel's 1, so DynamicCam takes its non-wheel path (MouseZoom.lua:124-205, increments ~= 1: the game's plain zoom). A real wheel there is its eased 2 to 4.5 yards in 0.1 s: it needs a real scroll to time.
Run 5 (wheelzoomdc asidenote, q6e01, Forever, DynamicCam loaded): the note shows on the Wheel Zoom tab and names DynamicCam, 5 of 5 settings greyed, nothing overlapping, shot opened and looks right. Proven.
Still open: does the player have DynamicCam loaded (their clip's slow ease is the game's, not DynamicCam's eased wheel: its Reactive Zoom would be fast), or is Reactive Zoom off for them. Needs their /cine log.
