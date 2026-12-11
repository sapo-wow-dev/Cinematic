# Controller Forever: Edit Layout's Off seen, and no frames rebuild per XP gain or roster change (fix card)
Fix: (a) Edit Layout's Off / On was never noticed: we post-hooked layout.gameWindowToggle, which Controller Forever never calls (its X calls a local toggleOff, ControllerForever_Layout.lua:4627, 5043), so a window it made see-through stayed faded by CineMode too and fought its SetAlpha hook. (b) OffChanged was post-hooked on setRingHidesXP (every PLAYER_XP_UPDATE) and applyFrameInGroup (every GROUP_ROSTER_UPDATE) and bumped ns.frameYieldStamp each time: a whole frames rebuild (every managed frame let go or asked again, BuildManagedList) per kill and per roster change
Found by: checkup 2026-12-11 (commit e7e11971's Controller Forever support)
Code: Support/ControllerForever.lua: OffChanged (now with AskOff, offNow/offWas), its hooks at load (+ SplitFrames.playerFrameChanged, one look at load)
Clients: both (Controller Forever is Forever only; the code runs on both)
Base: e619d939

## Before / after
- Before: a window switched Off in Controller Forever's Edit Layout stayed CineMode's: CineMode faded and brought it up while its hook pushed it back to 0 (Off held, but our pass fought it each time); On, CineMode didn't pick it up again till something else rebuilt the frames. Each XP gain with its XP Ring loaded and each roster change asked for a whole frames rebuild, nothing having changed.
- After: Off / On in Edit Layout is noticed (its toggleOff tells its Split Frames, :4654, which we post-hook): one rebuild, the window left to it while Off and ours again when On. Its XP Ring and party hide: one rebuild when what it holds changes, none otherwise.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FollowOwnAlpha LetGo frameYieldStamp AddFeatureYield`, read every hit.)
- Players: Controller Forever users; nobody relies on the extra rebuilds. HeldOff (ns.AddFrameYield) still asks gameWindowOff live for each frame: unchanged.
- Other features: ns.frameYieldStamp is read only by SyncSwitches (Frames.lua ~13071); other bumpers (Support/ForeverImmersion.lua, Dev tests) untouched.
- Other addons: Controller Forever only. Its SplitFrames.playerFrameChanged is called only from toggleOff and applyFrameInGroup (on a change), both in Layout.lua (read v3.9.68): a post-hook, its own code runs as before.
- Tests that encode it: Tools/offline/controllerforever.lua check 4 (Off list asked live, unchanged: run below); Dev/ControllerForeverSupportTest.lua (no Off step; an "off" step added, below).

## States (the matrix)
How it holds the window (Edit Layout's local toggleOff, gameWindowToggle, XP Ring setRingHidesXP x20, party hide applyFrameInGroup x20), whether it held it already, whether the call changes anything for our frame (no: Off / On on a window not ours; the same ring / group state again). Outcome: our frame faded, left to it, or unmanaged after the next scan, and the frames rebuilds asked for.
Test: Tools/offline/cfoffmatrix.lua forever
Test: Tools/offline/cfoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cf-off-changes | via=editLayout start=free change=yes | ours=faded rebuilds=0 | ours=left rebuilds=1 |
| cf-off-changes | via=editLayout start=free change=no | ours=faded rebuilds=0 | ours=faded rebuilds=1 |
| cf-off-changes | via=editLayout start=held | ours=faded rebuilds=0 | ours=faded rebuilds=1 |
| cf-off-changes | via=ring start=free change=yes | ours=left rebuilds=20 | ours=left rebuilds=1 |
| cf-off-changes | via=group start=free change=yes | ours=left rebuilds=20 | ours=left rebuilds=1 |
| cf-off-changes | via=ring start=held change=yes | ours=faded rebuilds=20 | ours=faded rebuilds=1 |
| cf-off-changes | via=group start=held change=yes | ours=faded rebuilds=20 | ours=faded rebuilds=1 |
| cf-off-changes | via=ring change=no start=free | ours=faded rebuilds=20 | ours=faded rebuilds=0 |
| cf-off-changes | via=group change=no start=free | ours=faded rebuilds=20 | ours=faded rebuilds=0 |
| cf-off-changes | via=ring change=no start=held | ours=left rebuilds=20 | ours=left rebuilds=0 |
| cf-off-changes | via=group change=no start=held | ours=left rebuilds=20 | ours=left rebuilds=0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Controller Forever users with its XP Ring, Hide Your Frame in a Party or Edit Layout's Off. Measured offline (cfoffmatrix): 20 XP gains or roster changes that change nothing asked for 20 whole frames rebuilds, now 0; a real change asks for 1. Cost per XP gain / roster change now: one pairs() over its Off list (a few names) and 2 pcalls of gameWindowOff, no garbage (two kept tables swapped and wiped); before, a rebuild (every managed frame asked FrameYieldedTo up its parents, plus BuildManagedList). Edit Layout's Off / On: two compares (gameWindowToggle's hook stays, it's never called), one rebuild. Not proven in game: that v3.9.68's Edit Layout X reaches toggleOff -> SplitFrames.playerFrameChanged (read: Layout.lua:4627-4655, 5043; SplitFrames.lua:920, loaded by its .toc:85), a later version renaming it (then Off goes unseen as before: no error, pcall'd post-hook); the dev test's new "off" step drives gameWindowToggle, which reaches the same toggleOff.
