# Shoulder Cam: our cameras' zooms never ask the other way when the smooth zoom turns on mid-zoom (fix card)
Fix: with Vertical offset's tilt turning on while one of Cinematic's cameras zooms, the zoom asked back the other way for a moment (a dip back), as the old path's asks ran 0.25 s ahead of the path
Found by: checkup 2026-12-11 (edf4f7f0's handover)
Code: Camera/CameraScripts.lua: StepZoom (the smooth branch); Camera/QuestCam.lua: StepZoom (the smooth branch)
Clients: both
Base: e619d939

## Before / after
- Before: a camera script's zoom or the quest cam's (also the Chat Cam's, which borrows it) started with the smooth zoom off (ns.SmoothZoomOn false: the old path, asking every 0.1 s, 0.25 s ahead of the path). ns.WantSmoothZoom turns it on at the Shoulder Cam's next POLL (up to 0.2 s later) mid-zoom: what was asked is past the path there, so the smooth branch's first asks went the other way (CameraZoomIn on a zoom out, or out on a zoom in): the camera dipped back, then went on.
- After: while the path runs (t < T), the smooth branch asks nothing against the zoom's way; it waits for the path to catch up with what's been asked, then goes on. After the path (t >= T) unchanged: what's left is asked either way, from where the camera is.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SmoothZoomOn ZoomAsk WantSmoothZoom`.)
- Players: anyone with Vertical offset above 0 (default 25%, unreleased) whose tilt turns on while one of our cameras zooms (a camera's end handing the tilt back as its zoom back starts, the quest cam's zoom back). Nothing saved changes.
- Other features: the two StepZooms' callers only (the script watcher, the quest cam's loop; the Chat Cam through ns.QuestCamZoomTo). The old path (smooth zoom off) is untouched.
- Other addons: none.
- Tests that encode it: Tools/shoulder-sim/tilt.lua's camall (the smooth zoom on from the start: no change there), Tools/camera-sim (the smooth zoom off: untouched), Dev/ShoulderCamTest.lua's camera/vista steps (in game). None pins an ask against the zoom's way.

## States (the matrix)
The camera (a script's zoom step, the quest cam's zoom), the zoom's way (out, in), the smooth zoom (on the whole way, off the whole way, turned on 40% in, turned off 40% in), the client. Outcome: any ask against the zoom's way while the path runs ("reverse") or none ("one-way"), and whether it ends at the goal ("lands").
Test: Tools/offline/zoomhandovermatrix.lua forever
Test: Tools/offline/zoomhandovermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| zoom-handover | smooth=flip | reverse lands | one-way lands |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one compare a steered zoom's frame, only while the smooth zoom is on; the old path and the path's end unchanged. Retail and Classic Era run the smooth branch too (the user kept it on everywhere, 2026-12-11), not measured there: in-game only. Not proven offline: the game's own zoom under the tilt (the matrix's camera is the camera sim's stand-in); in game, a camera's zoom started just before the tilt comes back should go on without a dip (Tools/tests/shoulder-tilt-camera-ease.md's camera step, for the test skill's next run).
