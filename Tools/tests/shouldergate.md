# Shoulder Cam start after a reload: test ledger
Goal: with the Cameras heading on CineMode, the Shoulder Cam starts as CineMode comes on after a /reload, not at the next target, zone or fight.
Code: Camera/ShoulderCam.lua (ApplyShoulderCam), Core.lua (RefreshOutsideCine, OutsideBlocked), Dev/ShoulderCamTest.lua (`/cine debug shouldergate`)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | After a reload with outsideCineCameras off, how long after ns.lastCinematic goes true does ApplyShoulderCam take the camera on? | forever | 0.00 s: both at 2.00 s after the file loaded (proven) | offline Tools/offline/shouldercinegate.lua passes (stand-in: no real tick, no real load order) |
| Q2 | Does the offset then read over 0.05 within 3 s (not held by the Show in row or a pause)? | forever | yes: 0.13 s after CineMode lit (2.13 s, value 0.11), not paused (proven) | same |
| Q3 | How long is the gap between the reload and CineMode lighting (calmTime 30, Start in CineMode on)? | forever | 2.00 s from the file loading (first frame 0.36 s, not lit yet) | the saved 18:17 log: "state: cinematic" within 1 s of a reload, nothing written for 25+ s |
| Q4 | As CineMode ends and returns by its switch, does the offset glide (no jump), over about 1.5 s? (B165) | forever | offline yes: 87 and 91 frames, old code 1 frame (shoulderdrivematrix.lua); in game yes: 1.25 s both ways (proven, q288a) | shouldergate ease |
| Q5 | The same as a real fight starts and ends (Exit CineMode's In combat ticked), and does it look smooth? | forever | yes: 1.26 s both ways, "Smooth glide" (proven) | q288a |

## Plan tree
Q1 <= 1 s: the fix holds in game; done. Q1 never or late: the first write waits on something else (the Show in row's facts, the director): log shows which time came first (cine, applied, offset, pause) and the next run adds the cause's probe.
Q3 is read from the same timeline (first frame, CineMode lit).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qf7be | 2026-12-18 | shouldergate | nothing | test bug: the arm flag was read as the file loaded, before saved variables; no watcher, step 2 skipped |
| qea7f | 2026-12-18 | shouldergate | Q1, Q2, Q3 | none; 2 pass, 0 errors |
| qc14f | 2026-12-25 | shouldergate ease fight | nothing | test bug: the first wait's check was already true, so the kit waited for a change; then yourself targeted held the camera in the middle and the box never said so. Never rehearsed: now Tools/offline/shouldergatekit.lua |
| q288a | 2026-12-25 | shouldergate ease fight | Q4, Q5 | none; 6 pass, 0 errors: 1.25 s off, 1.25 s on, 1.26 s into a fight, 1.26 s after it; biggest step in a frame 0.05 of 1.60; the user: Smooth glide. Retail not run |
