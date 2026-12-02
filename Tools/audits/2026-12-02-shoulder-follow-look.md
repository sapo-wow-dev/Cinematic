# Shoulder Cam: the frames' look asks the game less (fix card)
Fix: the frames' full look, 4 times a second while resting, was ~0.016 of the driver's 0.042 ms a frame (run qfb0d)
Found by: the user, 2026-12-02 ("Yes, do it here": make the 4-a-second look cheaper), after 2026-12-02-shoulder-driver.md
Code: Camera/ShoulderCam.lua: NameOf, Hangs (HangsWalk, hangsSeen), Mover (moverSeen), PutBack, FollowStep, the driver's rest look
Clients: both
Base: 1928aa6

## Before / after
- Before: each look read every followed frame's name and every anchor's name (18 a look), walked a chained frame's
  anchors up to three times (for itself, as the one another rides on, and the cast bar twice), and read the zoom and
  the offset three times: 58 protected calls a look (Tools/offline lookbench, 13 frames as in game, 2026-12-02).
- After: names kept (a frame's never changes; one not readable plainly is asked again); what each frame hangs on and
  whether it moves worked out once a look (emptied as each look picks its frames); the zoom and the offset read once
  for a resting look. 41 protected calls a look, no name reads. Where frames go: the same.

## Who relies on the old behavior
- Players: nothing changes on screen.
- Other features: none call Hangs, Mover or the names (file-local).
- Other addons: a frame of theirs re-anchored mid-look: the look works with what it read at its start, as before
  (the next look sees the new anchor).
- Tests that encode it: Tools/offline/shoulderfollowmatrix.lua and shoulderdrivematrix.lua (unchanged).

## States (the matrix)
The follow matrix (the game still or moving a frame, behind or over your shoulder, height 0 or 20, then nothing, the
swing timers unpicked or all off, with a chained frame) and the driver matrix (every change that moves the Shoulder
Cam, with frames following or not), both clients.
Test: Tools/offline/shoulderfollowmatrix.lua forever
Test: Tools/offline/shoulderfollowmatrix.lua retail
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail

## Meant to change
None: every cell as before.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: everyone with Frames follow you on. A frame renamed after it's made (the game doesn't) would keep its old name
here. Pinned: both matrices unchanged on both clients; the replay bench (3 recordings vs 1928aa6) makes the same calls
into the game. In game: perf step 9 times a look, step 12 the driver standing still.
