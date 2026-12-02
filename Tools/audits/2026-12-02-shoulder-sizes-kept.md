# Shoulder Cam: your size and the view's width kept between events (fix card)
Fix: your model's size and the view's width were worked out ~9 times a second standing still (0.03 + 0.02 ms each, run q0c16)
Found by: perf step 9's part timings, run q0c16, 2026-12-02; the user: "this should be set on login and then we handle events for the rest" (druid shapeshift, shaman Ghost Wolf and mounts; more later)
Code: Camera/ShoulderCam.lua: sizes (Forget, Recheck), ns.ShoulderModelScale, ns.ShoulderViewWidth, WorldFrame's OnSizeChanged hook, ApplyShoulderCam, the events frame (PLAYER_MOUNT_DISPLAY_CHANGED, CVAR_UPDATE cameraFov); the perf test's timing parts
Clients: both
Base: HEAD

## Before / after
- Before: every look and every full check worked your size out (your race and sex, your form, your mount, the saved
  and built-in sizes) and the view's width (cameraFov, the world view's shape) afresh.
- After: kept. Your size afresh on a shapeshift (druid forms, Ghost Wolf: UPDATE_SHAPESHIFT_FORM, the model's own
  UNIT_MODEL_CHANGED as before), a mount (PLAYER_MOUNT_DISPLAY_CHANGED), and any ApplyShoulderCam but the driver's own
  look (a calibration saved or reset, a profile, the swap key, a zone, logging in); not kept while a form swap's under
  way (asked each time then, as before). The width afresh as the world view's resized (the letterbox too: it now wakes
  the resting driver at once, which before caught up at its next look) or cameraFov changes. The driver's look every
  0.2 s compares your form, whether you're mounted and cameraFov with the kept ones, for an event missed.

## Who relies on the old behavior
(`grep ShoulderModelScale ShoulderViewWidth`, read every hit.)
- Players: nothing on screen changes. A size-changing spell with no shapeshift or model event isn't followed: not
  known if any fires none (the user adds those events when ready).
- Other features: Camera/ShoulderCalibrate.lua reads both; every write of a saved size (ShoulderCalibrate.lua 190 and
  409, Dev/ShoulderCamTest.lua 482 and 686) is followed by ns.ApplyShoulderCam, which works them out afresh.
- Other addons: none.
- Tests that encode it: Tools/offline/shoulderghostwolf.lua changed race, form and saved sizes with no events (below).

## States (the matrix)
The driver matrix (every change that moves the Shoulder Cam, frames following or not) and the follow matrix, both
clients; the Ghost Wolf test (forms, races, saved sizes).
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail
Test: Tools/offline/shoulderfollowmatrix.lua forever
Test: Tools/offline/shoulderfollowmatrix.lua retail

## Meant to change
None: every cell as before.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/shoulderghostwolf.lua | its steps (no expected value changed) | forms, a race and saved sizes changed with no events | the game's UPDATE_SHAPESHIFT_FORM on each form change, PLAYER_ENTERING_WORLD for the other race, ns.ApplyShoulderCam after each saved size (as every calibration does) | the user, 2026-12-02: "Yes, change it" |

## Risk
medium: every Shoulder Cam player; your size is the offset's size. A shapeshift or mount the events miss is caught
within 0.2 s by the look's compare. Pinned: both matrices unchanged on both clients; the Ghost Wolf test's values as
before, and the same on the code before this change; the replay bench (3 recordings) makes the same calls into the
game. Not proven offline: the mount event on Forever, the letterbox's resize hook (perf step 9 times both parts).
