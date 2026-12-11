# Frames: a clash row's Ours undone keeps a support file's own follow (fix card)
Fix: switching a found clash row from Ours back to Theirs (or forgetting it) cleared the frame's own-alpha follow even where a support file had set it, so CineMode faded that frame the plain way until a /reload
Found by: audit 2026-12-10 (checkup)
Code: Frames.lua: ns.FollowOwnAlpha
Clients: both
Base: a918ded0

## Before / after
- Before: a frame a support file follows (its own alpha watched, or hooked at once: ControllerForever's, Questie's tracker, EllesmereUI's minimap...) that also had a clash row: Ours then Theirs, or the clash forgotten, and CineMode stopped following the addon's own alpha on it till a /reload (fades over what the addon set, flicker back).
- After: the clash row's off undoes only what its own Ours set (marked "clash"); a support file's follow stays. A frame no support file follows is as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FollowOwnAlpha ownAlphaNames hookedNames`, read every hit.)
- Players: nothing saved changes; db.clashesFound and conflictPicks as before.
- Other features: Conflicts.lua ApplyClash is the only caller passing off (true/false). Support files (ControllerForever, DaylightUI, EllesmereUI, FlareUI, FramesForever, GamepadXIV, Prat, Questie) call it with off nil: unchanged (set for good). FadeWithRow writes the same tables as before. Frames.lua's scan reads both tables only as true/false.
- Other addons: the support files above.
- Tests that encode it: Tools/offline/addonclash.lua (Ours follows, back to Theirs yields, forgotten fades as before, no support file): unchanged.

## States (the matrix)
A support file's follow of the frame (none, watched, hooked), the row's picks (Theirs, Ours, Ours then Theirs), the clash kept or forgotten. Client both.
Test: Tools/offline/clashfollowmatrix.lua forever
Test: Tools/offline/clashfollowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| clash-follow-keeps-support | support=follow picks=ours after=forgotten | yield=no own=no set=left | yield=no own=yes set=left |
| clash-follow-keeps-support | support=follow picks=oursThenTheirs after=forgotten | yield=no own=no set=left | yield=no own=yes set=left |
| clash-follow-keeps-support | support=followHook picks=ours after=forgotten | yield=no own=no set=left | yield=no own=yes set=putBack |
| clash-follow-keeps-support | support=followHook picks=oursThenTheirs after=forgotten | yield=no own=no set=left | yield=no own=yes set=putBack |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only frames that have both a support file's follow and a found clash row (rare: a support-followed frame is normally never flagged, entry.ownAlpha); seen after Ours -> Theirs then the clash forgotten or the yield ending. Cost: runs once per pick change per name, no garbage (a string constant), no game API. Not proven offline: a real support file's frame with a saved clash at login (the order support load / RestoreClashes); the matrix sets the follow after the clash is found.
