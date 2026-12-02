# Shoulder Cam: the frames' look works on hooks (fix card)
Fix: the frames' look, 4 times a second standing still, worked out afresh what each frame hangs on (0.12 ms) and read each frame's points (0.09 ms) of its 0.27 ms (run q240f)
Found by: perf step 9's part timings, run q240f, 2026-12-02; the user: "Hooks-only look"
Code: Camera/ShoulderCam.lua: followRest (MarkMoved, MarkChain, Hook, dirty, rewalk, unhooked), PickFollows, HangsWalk, FollowStep, the events frame (PLAYER_REGEN_ENABLED/DISABLED)
Clients: both
Base: HEAD

## Before / after
- Before: each look read every followed frame's points (still where we put it?) and walked every frame's anchors
  (what it hangs on, whether it's the one to move), whether or not anything had moved. Hooks on the followed frames'
  SetPoint, ClearAllPoints and SetAllPoints only woke the look early.
- After: both kept from look to look. A followed frame's points are read again once a hook saw it moved (now also
  ClearPoint, AdjustPointsOffset, SetPointsOffset, ClearPointsOffset where the client has them); what hangs on what is
  worked out again once a followed frame or a frame of its chain (hooked too, as found) moved, the picks changed, a
  frame was newly found, or a fight started or ended. A frame whose SetPoint can't be hooked is looked at in full
  every look, as before. Where frames go: the same.

## Who relies on the old behavior
- Players: nothing on screen changes, but a frame moved some way the hooks don't see (none known) would be followed
  only after the next move they do see.
- Other features: none call these (file-local). ns.ShoulderFollowMarks counts the chain hooks too.
- Other addons: their frames a followed one hangs on are post-hooked (hooksecurefunc: no taint).
- Tests that encode it: Tools/offline/shoulderfollowmatrix.lua's stand-in never ran hooks (below).

## States (the matrix)
The follow matrix (the game still or moving a followed frame, behind or over your shoulder, height 0 or 20, then
nothing, the swing timers unpicked or all off), its rest checks and a new chain check (the PRD on a holder of the
game's that's hung under the cast bar and taken off again), and the driver matrix, both clients.
Test: Tools/offline/shoulderfollowmatrix.lua forever
Test: Tools/offline/shoulderfollowmatrix.lua retail
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail

## Meant to change
None: every cell as before (the matrix as changed below, run on the code before and after).
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/shoulderfollowmatrix.lua | its stand-in (no pin changed) | hooksecurefunc did nothing, as offline everywhere | a hook on a frame's method runs after it, as in the game (global functions' hooks still off); a chain check added | the user, 2026-12-02: "Yes, OK" |

## Risk
medium: everyone with Frames follow you on. Pinned: both matrices unchanged on both clients, the new chain check the
same on the code before and after, the replay bench (3 recordings vs HEAD) the same calls into the game; a look
standing still makes no point reads (41 protected calls before, the lookbench). Not proven offline: the hooks on the
game's real frames (perf step 9 times a look; the follower's move hooks are counted in step 12).
In game (run q0f2e, Wetlands, 106 fps, 7 pass): a look 0.108 ms (0.21-0.27 in q0c16, q240f); the driver 0.016 ms a
frame in CineMode (0.022 in qeedf, the same place at 104 fps); the move hooks fired 0 times in 20 s, 13 frames hooked.
