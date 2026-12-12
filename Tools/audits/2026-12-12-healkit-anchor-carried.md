# HealKit: its holder added by hand, its target frames fade on (fix card)
Fix: players who had added HealKit's whole holder (HealKitAnchor) by hand would have had its target and target's target frames stay up from the update on
Found by: checkup 2026-12-12 (the code audit of 418885cb); the user picked it
Code: Frames.lua: ns.RowsFromHolders, ns.DefaultNewAddons, ns.PruneBuiltInExtras; Support/HealKit.lua
Clients: both (HealKit itself: WoW Forever only)
Base: 823bbc3b^

## Before / after
- Before: the holder has the party and raid frames in it, which fade with the Party frames and Raid frames rows since 418885cb, so it's dropped from your added frames at login. Its target and target's target frames, in it too, then went by their new rows, which start on Always.
- After: those two rows start fading, with the holder's own Show in ticks. Focus, its target, the tanks, Quick Buff and the cooldown icons were never in the holder: as any new addon's rows.

## Who relies on the old behavior
(`python -I Tools/audit.py refs DefaultNewAddons PruneBuiltInExtras extraFrames`, every hit read.)
- Players: nobody yet: 418885cb isn't in a release.
- Other features: ns.DefaultNewAddons gives a row just carried no Default row settings. No other addon's rows have a `from`.
- Other addons: none.
- Tests that encode it: healkit.lua, healkitkit.lua: unchanged.

## States (the matrix)
The holder added and fading, added and kept up, or not; the Default row on Always or not; HealKit's rows new, met before, or no addon ever noted; the holder's In combat; HealKit installed or not. Two logins each.
Test: Tools/offline/healkitanchormatrix.lua forever
Test: Tools/offline/healkitanchormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| healkit-anchor | added=fading seen=new installed=yes default=always tick=on | * | target=fades tot=fades focus=up combat=on |
| healkit-anchor | added=fading seen=new installed=yes default=always tick=off | * | target=fades tot=fades focus=up combat=off |
| healkit-anchor | added=fading seen=new installed=yes default=fades tick=on | * | target=fades tot=fades focus=fades combat=on |
| healkit-anchor | added=fading seen=first installed=yes tick=off | * | target=fades tot=fades focus=fades combat=off |
| healkit-anchor | installed=yes | * | * |
| healkit-anchor | installed=no | * | * |

(The last two: against v2.1.55, which has no HealKit rows at all (418885cb brought them), every cell differs. Against the
commit before this one only the four above change, and the test pins every cell.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with HealKitAnchor in your added frames, once. Not covered: a saved profile other than the one in use, which takes the new rows' own start, as with every new addon's. Not proven in game.
