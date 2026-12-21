# Wheel Zoom speed (B89, 2026-12-18)

Runs: q3c31 (cut off by a /reload, nothing ran), q0612 (wheelspeed, DONE), qbb01 (movespeed, DONE but its stop was wrong).

## Reevaluation before run 4
- Broke: movespeed called only MoveViewOutStop; DynamicCam's own stop sets both speeds to 0 first (LibCamera.lua:186), so every MoveView trace after the first ran to the farthest zoom (+9 yd from 6) and GetCameraZoom read the end value at once.
- Unknown: whether MoveViewOutStart/InStart with a real stop makes the camera arrive sooner than CameraZoomOut (bubble height at rate 1); whether DynamicCam's OutQuad shape (2 yd over 0.1 s) lands on its 2 yd; whether GetCameraZoom follows the camera when MoveView drives it (trace 1 of qbb01 moved 9 frames, the rest 1); the camera's time for a 1 yd notch and a fast scroll at rate 3 (the rate halved the game's own 1 yd, 0.31 s to 0.16 s).
- Covers: movespeed now halts the DynamicCam way and logs the bubble for six traces (rate 1 and 3) and GetCameraZoom for five; it can't tell the player's wheel gaps (asked in the reply).

## Reevaluation before run 10
- Broke: runs 1 to 9 tuned how far and how soon the game's ease arrives. The user's target is DynamicCam's feel, a camera driven each frame ("a crazy fast dolly"), which no asked goal gives: after ab4f1281 it still doesn't feel like the clip.
- Unknown: does MoveViewOutStart/InStart driven each frame move the camera at the speed asked, on Forever and retail? Which stop lands on the goal (stop alone, stop then goal, goal each frame, goal with the drive, stop when GetCameraZoom gets there)? Does GetCameraZoom follow the camera while driven? Same zooming in, and at zoom speed 50? Does the distance rate change a driven move? How fast is it against the game's own ease?
- Covers: step dolly traces six ways by the bubble, out at rate 1 and 5, in and at speed 50 for the five driven ones, with GetCameraZoom's first frames: every question above. It can't say how it feels (the user looks on the built version), and not for mounted or first person.

## Reevaluation before run 13
- Broke: the plan was to make a named goal arrive sooner; the player wants a driven camera (qe12c, qa4dd settled how). The dolly is now built (Core.lua zoomKeys.Dolly) and has only run offline.
- Unknown: on real notches, is every drive followed, at Camera speed 2 and 5, small and large? Does it land and stop? Does a second notch mid-drive carry it farther, and the other way turn it? First person in and out? Is cameraZoomSpeed left alone? The same on retail? In a fight, mounted, in an instance? How it feels against DynamicCam?
- Covers: step dollywheel: real notches, speed 2 and 5, one and many, a turn, first person, speed 1 as control, both games. Not fights, mounts or instances (they need the user there: later run), nor the feel (the user's own scroll).

## Run q7159 (2026-12-21, Forever, shoulderpage dollywheel): 12 of 12
- The 0.1 s second look reaches first person (0.00, both cases). Seen on the way: the read rests at 1.4 for ~0.1 s first, and once went 0.0 -> 1.4 -> 0.0 (a flick from 15): a possible hitch on screen, not judged by eye.
- Open: retail, fights, mounts, instances, the feel.

## Run q8c9c (2026-12-21, Forever, shoulderpage dollystuck): the stop's ask comes up short
- After a real notch into first person the camera sat at 1.42 (offset on and off); the same ask again reached 0.000 each time. Built: one look 0.1 s after a drive ends (zoomKeys.Settle), and a goal under 1 yd heading in is 0.

## Reevaluation before run 16
- Broke: the drive's stop was taken to land by itself; near first person its ask comes up short.
- Unknown: does the 0.1 s second look reach first person, or is 0.1 s too soon? Do the other cases still pass? Retail? Fights, mounts, instances? The feel?
- Covers: dollywheel's two first-person cases (now verdicts) and the rest. Not fights, mounts, instances or feel.

## Run q12bf (2026-12-21, Forever, shoulderpage dollywheel): the dolly on real notches
- 10 of 11: followed on every notch (speed 2 and 5), 90% by 0.12 s (one notch) and 0.21 s (quick notches), stops, goes farther mid-drive, turns. cameraZoomSpeed untouched.
- Miss: toward first person it ends at 0.76 (goal 0.24 and 0). Retail waiting.
- Run qa7bf (dollyfloor): the game's own zoom and a test's drive both reach 0.000, so 0.76 is no floor; not reproduced. Open (step dollystuck): Wheel Zoom's own notch, Shoulder Cam offset on and off, what gets on in.

## Run qe12c (2026-12-21, Forever, shoulderpage dolly): the drive is a dolly only sometimes
- Game's own ask, rate 5, 5 -> 13 yd: 90% at 0.30 s. Driven and stopped the frame GetCameraZoom reached the goal: 90% at 0.10 s, landed 13.02.
- Most driven traces: GetCameraZoom read 15 (or 0 going in) on frame 1 and the game eased there (0.26-0.49 s). Rate 1 drives crawl (0.97 s).
- Settled on Forever (run qa4dd, step dollyarm): a MoveViewOutStart(0) / InStart(0) left running on the frame before the drive makes it follow 6 of 6, out and in; every other lead-in 0 of 24.
- Open: the same on retail (qe12c and dollyarm queued there).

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

2026-12-20, the player on Discord: DynamicCam was off ("I turned off all other mods"), so the DynamicCam case above is not theirs.
Queued q3276 (wheelzonearm, retail): which Shoulder Cam states leave Wheel Zoom unarmed (switch off, tab off, notice unanswered, Show in rule where it's run), and the wheel-up key in each. Self-target not covered (TargetUnit is protected).

Run 6 (q3276, retail, 2 pass, 0 errors): armed with everything on; NOT armed with the Shoulder Cam switch off, the Wheel tab off, or the notice unanswered; armed with Always off outdoors (Eversong Woods: indoors and the other pauses not tried). The wheel-up key read told nothing (this character's wheel is an action button).
Lead, not tested: each notch is 1 yd by default (+2 when fast) with a 0.15 s glide, and Camera speed changes neither; DynamicCam asks 2 to 4.5 yd a notch (code read). q1e24: our 3 yd notch 0.32 s at rate 1, 0.21 at 3+, glide bound; our 1 yd notch never timed. So 5 may look like 1 at the default notch, and DynamicCam far quicker for the same scrolling.
Next run: real 1 and 3 yd notches at rate 1 and 5, bubble traced.

## Reevaluation before run 7
- Broke: the Wheel Zoom traces assumed the step's settings arm it. On Forever they never did (qd322, qbc91, qde3b: armed false, moves of 1 yd a notch) and the step only said "false". So the "0.38 s Forever" for Cinematic's notches, and qbc91's "0.36 s with DynamicCam off", timed the game's own scroll. Retail qd322 was armed (15 yd).
- Unknown: why it stays unarmed on Forever (a hold left on, the pause, the tab, or ApplyShoulderCam never asking), and whether a player could hit the same; the time of real 1 and 3 yd notches at rate 1 and 5.
- Covers: notchspeed logs what arming asks, the hold, both pause reads and the settings, then forces it on if unarmed so the notches are timed in the same run. It can't tell the player's Each notch or arm state.

Run 7 (qde3b) unarmed, nothing logged why. Run 8 (qa52a, Forever): unarmed again (asked false; switch, notice, Always, tab all true; not paused), then forced on. Cause from code and saved settings: the character has outsideCineCameras = false and the kit turns CineMode off, so ShoulderOn() is false (Core.lua OutsideBlocked). That is the default for new installs. The tab greys by ns.PageSetting, so it still looks live.
Timings, forced on, 90% of the move, Camera speed 1 -> 5: one notch of 1 yd 0.34 -> 0.23 s; of 3 yd 0.30 -> 0.21; 8 notches of 1 at 0.2 s 1.33 -> 1.19 (the game's own 1.24); flick of 5 with +2 fast (11 yd) 0.43 -> 0.36. So while scrolling steadily at 1 yd a notch, 5 is hardly different from 1: the distance a notch sets the pace.
qc4cf (wheelzonearm, retail) removed unrun, the user's call: the gate is our own Lua, the same on both clients. So "unarmed with Cameras held to CineMode" rests on code, run qa52a and the saved settings; the tick was never flipped in game.
Reply drafted (rewritten after the build below). Not posted.
Built (the user, 2026-12-20): Camera speed over 1 makes a quick notch also go REACH (0.1) x (speed - 1) of the distance headed for (Core.lua zoomKeys.Notch). Run qadc6 (Forever, level 2 priest, armed by itself, 11/11, errors +0; q32fc before it was stopped after 2 traces), Camera speed 1 -> 5: single notch same distance, 90% in 0.35 -> 0.22 s; 3 quick notches from 4 yd end at 11 -> 15 yd, 90% 0.38 -> 0.27 s; 5 quick 15 -> 15, 0.43 -> 0.31; 8 notches 0.2 s apart 12 yd in 1.33 s -> 15 yd in 0.61 s. Not run: retail, speeds 2 to 3 in game, zooming in.
Open: the Wheel Zoom tab looks live while CineMode holds the Shoulder Cam (a note there, as the DynamicCam one, is the likely fix). The player's arm state and Each notch are unknown.

Clips measured frame by frame (2026-12-20, on-screen width, a rough distance ratio): IMG_5339 (ours) moves at a steady pace, about 2 ratio units a second: out 0.4 to 2.4 s (1x to 5x), part way back to 3.6 s, out again to 6.1 s. No ease or jump, far slower than one big game zoom (qd322), so the pace looks set by how much each scroll asks, not by the camera's catch-up speed. IMG_5340 (DynamicCam): out in about 0.6 s, back in about 0.4 s; from 4 s the camera turns. No scroll clicks audible. The clip can't tell armed from unarmed: both notches are 1 yd by default.

2026-12-21, the user's own save had Glide 0, which skipped the dolly, so their play never showed it. Built: Camera speed over 1 drives at Glide 0 too, over zoomKeys.DRIVE (0.15 s).
Run 17 (qd65b, dollywheel, Forever, 14 pass 0 fail, errors +0): Glide Off one notch out 90% in 0.12 s, ended 13.02 for 13.00; Glide Off 3 quick notches in from 15, 90% 0.20 s, ended 0.00; the Glide 0.15 cases as q7159. Still there: into first person rests at 1.4 for about 0.1 s before 0.0. Not run: retail.

The user, 2026-12-21, after playing with the Glide Off dolly: "Feels right". Reply draft rewritten for the dolly, not posted.

Action Zoom (a second card on the tab, Tools/action-zoom-plan.md): built 2026-12-21, offline wheelzoom.lua and shoulderpage.lua pass. Run 18 q6913 (actionzoom, Forever) queued: stops, the pause, first person, the page.
Run 18 q6913: 9 pass 2 fail. Both fails the test's: this character's farthest zoom is 15 yd (cameraDistanceMaxZoomFactor 1), so Far (22) lands at 15. The step now sets 2.6 for the run. Flick, pause, turn back, first person, the page: pass.

## Reevaluation before run 19
- Broke: run 18's step assumed the farthest zoom holds 22 yd; this character's is 15 (cameraDistanceMaxZoomFactor 1). The step now sets 2.6 itself.
- Unknown: does a scroll from Medium land on Far (22) and from Far on the farthest? Does the dolly (Smooth and Action) work on retail? In a fight? Does dragging and clicking a dot work with a real cursor?
- Covers: step actionzoom answers the first. Retail: runs qe12c, qb08c, q12bf wait for a retail login (Action is not queued there). A fight and a real cursor need the user's hands: not in this hands-off run; the drag and click are checked offline (shoulderpage.lua), and the user tries them after.
Run 19 q518d: 10 pass 1 fail. Medium to Far 22.01 landed. The fail: Quick Cams (queued just before) had the farthest raised and gave 15 back at 13:08:57, over the step's 2.6. The step now waits for no hold first; not rerun.

Pause row (2026-12-21): Short 0.3, a seconds box, the pause from the last scroll. Offline pass. Run 20 queued (actionzoom): short pause vs a long flick, the box, its shot.
Run 20 q086b: 14 pass 0 fail, errors 0. 0.3 s pause holds a 0.9 s flick and releases; box saves 0,8 as 0.8; three shots checked.
