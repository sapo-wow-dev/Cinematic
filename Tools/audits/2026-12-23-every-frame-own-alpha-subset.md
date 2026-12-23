# Frames: the every-frame own-alpha check looks only at the frames EllesmereUI sets (fix card)
Fix: With EllesmereUI loaded, Cinematic read the alpha of all 85 own-alpha frames it follows every frame, 43 of them with no hook, 42 hooked, chat and other addons' included, none of them EllesmereUI's doing.
Found by: player case (a Discord thread, 2026-12-23) and the ownsync test, runs qe862, q7a6e, qb95b, q354a
Code: Frames.lua: SyncAllOwnAlpha; Support/EllesmereUI.lua: ns.EllesmereEveryFrame, ns.syncFilter; Support/FlareUI.lua: ns.syncAllFrames
Clients: both
Base: 5141decf

## Before / after
- Before: with EllesmereUI (ns.syncEveryFrame) ns.SyncOwnAlphas walked every own-alpha frame every frame (0.23 ms a frame in a deep recording, 99 frames).
- After: the every-frame check walks only the frames EllesmereUI is known to set the alpha of: the game's MicroMenuContainer, BagsBar, Minimap and ObjectiveTrackerFrame (Support/EllesmereUI.lua's own list) and the cooldowns group (its cooldown manager's viewers). Every other own-alpha frame is followed by its hooks and the frames pass at its pace, as for a player without EllesmereUI. EllesmereUI's own callbacks (its visibility updater and edge) still walk every frame; FlareUI loaded too (ns.syncAllFrames) keeps every frame every frame; the dev switch ns.perfOld.syncAll restores the old walk.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SyncOwnAlphas syncEveryFrame FollowOwnAlpha`, every hit read.)
- Players: EllesmereUI players only (FlareUI keeps the old walk, others never set syncEveryFrame). Nothing saved or migrated.
- Other features: the frames pass still syncs every own-alpha frame at its pace; hooked frames are followed by their hooks at once.
- Other addons: Support/EllesmereUI.lua (the filter is its own list), Support/FlareUI.lua (syncAllFrames). Support/ files that call FollowOwnAlpha for other addons are untouched.
- Tests that encode it: addonfights, addonfightmatrix, methods, partyflicker, secretease (and its "own" form), dockignore, gamepadxiv set syncEveryFrame or call ns.SyncOwnAlphas themselves with no filter: unchanged.

## States (the matrix)
The kind of frame (one of the four named game frames, the cooldowns group, any other, a hooked one), who syncs it (the every-frame check, a callback), which addon wants the every-frame check (EllesmereUI alone, EllesmereUI with FlareUI, none: the old way). Outcome: whether our record of the frame's alpha followed a change made behind the hooks' back at that sync, and after the frames pass.
Test: Tools/offline/ownalphasubsetmatrix.lua forever
Test: Tools/offline/ownalphasubsetmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| ownalpha-subset | kind=other caller=frame addon=eui | sync=followed pass=followed | sync=missed pass=followed |
| ownalpha-subset | kind=hooked caller=frame addon=eui | sync=followed pass=followed | sync=missed pass=followed |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: EllesmereUI players. A frame EllesmereUI sets the alpha of that is NOT in its list (and not hooked) would show its own alpha for up to one frames pass (about 0.2 s) before ours goes back, as it does without EllesmereUI. The known list is the one the support file itself names; the only way to find another is in game. Not proven offline: which frames EllesmereUI really writes (the ownsync run's per-frame counts, a flicker look at the micro menu, bags, minimap, tracker and cooldown viewers with EllesmereUI on). ns.perfOld.syncAll is the quick way back.
