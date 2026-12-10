# Shoulder Cam: a flight path eases the tilt out, our death camera cuts it (fix card)
Fix: Vertical offset's tilt was cut at once on a flight path with Cinematic's flight camera (839a635d said a flight path eases), and eased out under Cinematic's death camera (the other cameras cut it)
Found by: checkup 2026-12-10 (839a635d), the user chose "Flight eases, death cuts"
Code: Camera/ShoulderCam.lua: drive.tilt.OurCamera (and the comment in ns.ApplyShoulderCam)
Clients: both
Base: faf26119

## Before / after
- Before: Vertical offset above 0, taking a flight path with Cinematic's flight camera on (the Shoulder Cam's Flight tick off): the tilt went off in one step as the flight started. Dying with Cinematic's death camera: the tilt eased out with the side offset, under the death camera's opening.
- After: a flight path always eases the tilt out with the side offset, our flight camera on it or not. Our death camera cuts it at once, as the idle, quest and other cameras of ours do; after it, it eases back in from where the camera left you (drive.tilt.Share, unchanged).

## Who relies on the old behavior
(`python -I Tools/audit.py refs OurCamera shoulderCamHeight`, read every hit.)
- Players: anyone with Vertical offset > 0 (default 25% since 2026-12-10, unreleased) on a flight path with the flight camera, or dying with the death camera. Nothing saved changes.
- Other features: drive.tilt.OurCamera has one caller, ns.ApplyShoulderCam (drive.tilt.Share's "ours"). PauseReason, the offset's own ease and Frames follow you's drop (drive.tilt.k) are unchanged apart from k following the tilt.
- Other addons: none (Support/: 0 hits).
- Tests that encode it: Tools/offline/shoulderheight.lua:183 (OurCamera("show in") and ("flight") false with nothing playing): still passes. No ledger, engine rule or card.

## States (the matrix)
The pause's reason (flight, dead, mounting, Show in, an event camera "cozy", a playing camera "quest", none), the camera playing (ns.activeCam: none, flight, death, quest, idle, cozy) and the event's camera (ns.ActiveEvent: none, flight, cozy). Outcome: what ApplyShoulderCam asks, `paused and OurCamera(paused)`: cut / eases / none.
Test: Tools/offline/shouldertiltoursmatrix.lua forever
Test: Tools/offline/shouldertiltoursmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-tilt-ours | reason=flight playing=flight | cut | eases |
| shoulder-tilt-ours | reason=flight event=flight | cut | eases |
| shoulder-tilt-ours | reason=dead playing=death | eases | cut |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with Vertical offset > 0 on a flight path with the flight camera, or dying with the death camera; one function, two compares. Pinned: all 126 cells, both clients; shoulderheight.lua's tilt checks. Not proven offline (in game): a real flight path with the flight camera and Vertical offset > 0 (the tilt eases out over the offset's blend, no jump), and a death with the death camera (the tilt off at its first frame, back in eased after release/resurrect).
