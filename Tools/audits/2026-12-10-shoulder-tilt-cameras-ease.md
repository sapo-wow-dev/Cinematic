# Shoulder Cam: Cinematic's cameras ease the tilt out, only the death camera cuts it (fix card)
Fix: when one of Cinematic's cameras started, Vertical offset's tilt went off in one step (the side offset eased out), a jump at the camera's start
Found by: the user, 2026-12-10, "when starting a cam the new vertical offset is not smooth. we did something for this for the horizontal"; chose "All but death"
Code: Camera/ShoulderCam.lua: drive.tilt.OurCamera renamed drive.tilt.Cuts (the comments in drive.tilt.Share and ns.ApplyShoulderCam)
Clients: both
Base: HEAD

## Before / after
- Before: Vertical offset above 0, one of Cinematic's cameras starting (the idle camera, a scene's, the quest camera...), its Shoulder Cam tick off: the tilt off at once (839a635d, so the camera's opening wasn't tilted) while the side offset eased out.
- After: the tilt eases out with the side offset over that camera's own time, as a flight path's and Show in's do. Only you dead with Cinematic's death camera playing still cuts it ("Flight eases, death cuts"). The way back in unchanged (after the death camera: from the tilt-off pad over what's left, drive.tilt.Share).

## Who relies on the old behavior
- Players: anyone with Vertical offset > 0 (default 25% since 2026-12-10, unreleased) when one of Cinematic's cameras pauses the Shoulder Cam. Nothing saved changes.
- Other features: drive.tilt.Cuts has one caller, ns.ApplyShoulderCam (drive.tilt.Share's "cuts"). Frames follow you's drop (drive.tilt.k) now eases out with the tilt under our cameras, as under a flight path.
- Other addons: none.
- Tests that encode it: Tools/offline/shoulderheight.lua (the quest camera's "yours at once" and "k 0" checks: now eases; the cut checks moved to the death camera), Tools/offline/shouldertiltoursmatrix.lua's pins, Dev/ShoulderCamTest.lua's "camera" step (now checks the ease, and asks if it looked smooth). OK'd by the user 2026-12-10 (the answer "All but death").

## States (the matrix)
As Tools/audits/2026-12-10-shoulder-tilt-our-camera.md: the pause's reason, the camera playing, the event's camera. Outcome: cut / eases / none.
Test: Tools/offline/shouldertiltoursmatrix.lua forever
Test: Tools/offline/shouldertiltoursmatrix.lua retail

## Meant to change
Every cell where a camera of ours (not death) named the reason, playing or the event's: cut before, eases after.

| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-tilt-ours | reason=cozy | cut | eases |
| shoulder-tilt-ours | reason=quest | cut | eases |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/shoulderheight.lua | paused by our quest camera | yours at once | eases out, pad rising to the off pad | the user 2026-12-10 |
| Tools/offline/shouldertiltoursmatrix.lua | pins quest/cozy | cut | eases | the user 2026-12-10 |
| Dev/ShoulderCamTest.lua | camera step | tilt given back at once | eased out | the user 2026-12-10 |

## Risk
low: one function, the tilt's ease under our cameras only. Not proven offline: in game, the camera's opening frames slightly tilted while the tilt eases out (839a635d's reason for the cut); /cine debug shoulder's camera step asks.
