# Shoulder Cam: one driver that rests while nothing moves (fix card)
Fix: standing still, the Shoulder Cam's two loops (the poller, the follower) ran every frame, ~0.10 ms of our ~0.38 ms a frame idle
Found by: perf round 2, 2026-12-02 (runs q3bc7, qdb57, Forever); the user's "clean up shoulder cam ... more event based"
Code: Camera/ShoulderCam.lua: the poller and follower loops (now OffsetStep, FollowStep and the driver), Settled, RestLook, Freshen, Wake, Write, ApplyShoulderCam, UpdateFollow, the events frame; the self select FeatureLoop
Clients: both
Base: 9348222

## Before / after
- Before: two update loops every frame while the Shoulder Cam is on: the poller (Escape over NPC windows, the
  demo, the talk turn, the target turn, the offset: ~12 setting reads and ~5 strings a frame with every value
  already right) and the follower (the zoom, the offset and your target read every frame, a full look 4 times a
  second). The self select loop counted time every frame for a look 4 times a second.
- After: one loop, the driver. Awake (anything easing, held, followed by the mouse or waiting on a clock) it runs
  the same steps in the same order, reading the zoom and the offset once a frame. Settled, it rests: each frame it
  asks only the zoom; the frames' look stays 4 times a second (an awake frame if the offset isn't as written); every
  POLL (0.2 s) it applies the Shoulder Cam as before (pauses, outside changes, Escape's binding). Woken at once by
  ApplyShoulderCam (target changes, zones, forms, the swap key, settings), NPC windows, fights starting and ending,
  CVAR_UPDATE for the settings it writes, Edit Mode opening, a zoom, a followed frame moved. The self select look
  runs on a 0.25 s game timer. What the player sees is the same, but: the offset set from outside with no event,
  with no frames following, goes back within 0.2 s, not the next frame.

## Who relies on the old behavior
(`python -I Tools/audit.py refs shoulderFollower "Shoulder Cam poller" ShoulderFollowStep`, read every hit.)
- Players: nothing saved changes; no setting added.
- Other features: ns.ShoulderYouShift (Text on You) reads the offset as before (outside the driver's frame: read directly).
- Other addons: DialogueUI's camera (ns.DialogueUICameraOn): the driver stays awake while it runs, as the poller did.
- Tests that encode it: Dev/PerfTest.lua step 9 took the follower frame's OnUpdate (now ns.ShoulderFollowStep, and
  a rest/wake check added); Tools/offline/newtimers.lua lists "Shoulder Cam poller" (now "Shoulder Cam driver");
  Tools/audits/2026-11-30-perf-hot-timers.md names the poller (history, unchanged); the replay bench's calibration
  files list the old labels (Tools/sim, the sim-idle-match session told).

## States (the matrix)
The change that moves it (none, a zoom, a shoulder swap, yourself targeted then cleared, the offset set from outside
with CVAR_UPDATE or with none, an NPC window open then closed, an enemy targeted then cleared, Edit Mode open then
closed) x Frames follow you on or off, x the client. Each cell: the offset, the talk turn's and target turn's
strengths and the cast bar's place across at 9 set frames after the change, on the poller and follower (base) and
on the driver.
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail
Test: Tools/offline/shoulderfollowmatrix.lua forever
Test: Tools/offline/shoulderfollowmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-drive | change=outsidesilent frames=none | 1:1.50/0.00/0.00/0 2:1.50/0.00/0.00/0 5:1.50/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0 | 1:0.00/0.00/0.00/0 2:0.00/0.00/0.00/0 5:0.00/0.00/0.00/0 15:1.50/0.00/0.00/0 30:1.50/0.00/0.00/0 60:1.50/0.00/0.00/0 120:1.50/0.00/0.00/0 240:1.50/0.00/0.00/0 480:1.50/0.00/0.00/0 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/newtimers.lua | Camera/ShoulderCam.lua's hot labels | "Shoulder Cam poller", "Shoulder Cam follower" | "Shoulder Cam driver", "Shoulder Cam follower" | the user, 2026-12-02: "Yes, build it" (the plan named the perf step 9 test change and newtimers.lua's new row name) |
| Dev/PerfTest.lua | step 9 shoulderfollow | the follower frame's OnUpdate, timed | ns.ShoulderFollowStep, timed; then the driver's rest and a swap's wake | the user, 2026-12-02: "Yes, build it" (same plan) |

## Risk
medium: everyone with the Shoulder Cam on. A wake-up missed would leave the offset or the frames up to 0.2 s late
(the driver's look catches every state the poller did, at POLL, as ApplyShoulderCam always has). Pinned offline: the
18 cells x 2 clients match the old loops but the declared one; the replay bench (3 recordings) makes the same calls
into the game but our own hidden loop frame's Show (~5 a second fewer: the follower's frame is gone). Not proven
offline: CVAR_UPDATE coming for console or game writes of these settings (not known: the look every 0.2 s is the
backstop); Edit Mode's OnShow hook on the real frame; the driver's rest share in play (perf step 9 counts it, step
12 measures the cost).
