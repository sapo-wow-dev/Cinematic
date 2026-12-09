# Cameras: fewer setting writes, and our own writes wake nothing (fix card)
Fix: with a camera at work, its setting writes (each a SetCVar the game pays ~0.7 ms for) came many a second, and each one woke our update tick's second half, the director, the Shoulder Cam's self select and its resting driver
Found by: /perf 2026-12-06 (the user: "seems like the CPU cost gets high when they are on")
Code: Camera/ShoulderCam.lua: SetTalkShare, SetAimShare (ns.ShoulderTurnStrength), Write, the self select's and the events frame's CVAR_UPDATE; Core.lua: ns.NoteOwnSpeed, ns.NoteOwnCameraWrite, ns.IsOwnCameraWrite, the update tick's watch; Camera/Director.lua: sleepEvents; Camera/CameraScripts.lua: StepMove's write; Camera/QuestCam.lua: StepZoomRelease; Camera/ChatCam.lua: DebugTick, DebugLine, /cine chatcam debug
Clients: both
Base: HEAD

## Before / after
- Before:
  - The Shoulder Cam's talk turn and target turn wrote their two strengths almost every frame of a 3 s ease (3 decimals), ~360 writes a turn.
  - The camera scripts' turn speeds went out at every 5% change, tiny near the bottom: ~24 writes a second on the run camera, ~16 on the walk camera (offline play).
  - Quest Cam's zoom speed eased back with one write a frame (~120 an ease).
  - Chat Cam's debug log was on unless switched off: from the first line heard it walked every bubble's frames 4 times a second, read the plates every second and saved up to 40000 lines in the saved settings.
  - Every one of our camera writes woke the update tick's second half, the director (a rouse), the self select (a look next frame) and the resting Shoulder Cam driver.
- After:
  - The turns' strengths go in 20 steps (0.05 apart; 0 and 1 exact): 21 writes a setting a turn. The view turns the same way; a strength is the game's turning pace toward the target.
  - The scripts' turn speeds go out past 5% and at least 1: run camera 23.9 -> 17.5 writes a second, walk 16.3 -> 10.8 (offline play, the turn's distance kept: it adds up what's sent).
  - Quest Cam's ease back: past a 15% step (as the camera scripts' ease back): 23 writes, not 119.
  - Chat Cam's debug log: off unless `/cine chatcam debug` turns it on (chatCamDebugOn); a log saved before is let go of at the first line heard.
  - A CVAR_UPDATE for a setting still holding what we last wrote (ns.IsOwnCameraWrite) wakes none of the four. A change by the player or another addon still does.

## Who relies on the old behavior
- Players: anyone who used `/cine chatcam debug` to turn the log OFF now gets it off already; typing it turns it on. The old key chatCamDebugOff is cleared.
- Other features: the director's pad gate (GamePadEnable) is never one of our writes, so it still wakes. The update tick's parts read none of these camera settings.
- Other addons: DynamicCam and other camera addons writing the same settings change their value, so they're not taken for ours.
- Tests that encode it: Tools/offline/shoulderdrivematrix.lua's talk and enemy cells (the strengths at set frames); Tools/offline/speedwrites.lua (unchanged, passes); Dev/Prerelease.lua and Tools/offline/migrate-test.lua list chatCamDebug as a non-setting key (unchanged).

## States (the matrix)
The Shoulder Cam's change (none, zoom, swap, self, outside with or without the event, talk, enemy, Edit Mode) x Frames follow you on or off x the client. Plus the camera scripts' rest and watcher matrices, which must not change.
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail
Also (not matrices): Tools/offline/camwrites.lua (each fix's own checks, and the run and walk cameras played old
against new), Tools/offline/camerarestmatrix.lua (ALL PASS), Tools/offline/scriptwatchermatrix.lua (below).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-drive | change=talk | * | * |
| shoulder-drive | change=enemy | * | * |

(The talk turn's strengths at frames 15/30/60/120/240 were 0.02/0.07/0.26/0.74/0.32, now 0.00/0.05/0.25/0.75/0.30;
the target turn's at 15/30/60/120 were 0.01/0.04/0.13/0.37, now 0.00/0.03/0.12/0.38. Both frame settings, both clients.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/shoulderdrivematrix.lua | pins change=talk / change=enemy (both frames, both clients) | the smooth curve at 3 decimals | the same curve in 0.05 steps | the user, 2026-12-06: "Yes, measure + fix" (the plan named fix 1, "the strength in about 20 steps (e.g. 0.05 each)") |

## Not changed (checked)
- Tools/offline/scriptwatchermatrix.lua forever: 1 FAIL (script=zoomedOut cameras=on decision=seen director=on) is the same on HEAD without these changes (`audit.py diff --base HEAD`: 0 cells changed). Not from this fix.

## Risk
low-medium: everyone with a camera on. The turns' steps and the scripts' least step could show as small changes of pace (unseen at 0.05 steps offline; the game's low speeds are coarse anyway, forever.moveview.low-speed-coarse); needs eyes in game. A missed wake: a change of ours that another feature should hear (none found: no listener reads these settings for anything but its own wake). Pinned offline: the matrices above; in game: /cine debug perf camwrites (writes a second and a write's cost, old against new).

## Correction (2026-12-09)
Fix (a), the turns' strengths in 20 steps, is undone. It made both turns stutter in game (a player's report, gone on rolling back to v2.1.41). The "After" above was wrong: a strength is where the view is, not its turning pace. The game's focus follows it ~0.1-0.2 s behind (the "ramp" map run, 2026-11-11), so each step was a 0.2 s snap. The risk line's "needs eyes in game" was never done: the in-game run (q0b21) measured writes, not the look. Back to the smooth curve; shoulderdrivematrix's talk and enemy cells re-pinned to it (the user's OK); camwrites.lua check 1 now fails on steps. Perf ledger row 63. Fixes (b)-(e) stand.
