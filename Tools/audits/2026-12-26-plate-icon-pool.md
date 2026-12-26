# Plate icons: an icon goes with its plate's unit frame (fix card)
Fix: on WoW Forever a plate's unit frame comes from a pool; our quest mark, class icon, role icon, target mark and duel badge stayed on the frame they were made on, so they drew over another unit and their own plate had none
Found by: audit 2026-12-26 (the user: a lone quest icon, plates in random places)
Code: Plates/PlateParts.lua: ns.PlateIconHome (new), ClassIcon, RoleIcon, QuestIcon, TargetArrow; Effects.lua: Overlay (Duel Vision)
Clients: both (Forever's pool is proven; the same code runs on retail, whose order wasn't checked)
Base: a3537c2c

## Before / after
- Before: a quest mob's plate goes, its frame is handed to another plate, and a new quest mob gets the first plate: its mark showed on the other mob (no quest), and it had none. The same for a target's mark, a player's class or role icon and a duelist's border and badge.
- After: the icon is on the frame its plate has now, on that frame's bar, placed at once (no glide from the last spot). A plate with no frame draws none.

## Who relies on the old behavior
(`python -I Tools/audit.py refs questIcons cinematicClassIcon PlateMarkFrame PlateIconFrames`.)
- Players: nothing saved.
- Other features: Plate Layout finds the class icon by unitFrame.cinematicClassIcon: moved with it. Questie's and other addons' marks are pinned to our quest icon, by the icon: they follow it.
- Other addons: no Support/ file names these frames.
- Tests that encode it: none; nameicons, platelayout, platemarkskip, questiconscale and questmarksecret use the icons on a plate that keeps its frame.

## States (the matrix)
icon (quest, class, role, target, duel), the plate's frame (same, swapped, back to its first, none), client.
Test: Tools/offline/plateiconpoolmatrix.lua forever
Test: Tools/offline/plateiconpoolmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-icon-pool | frame=swapped | * | own frame |
| plate-icon-pool | icon=quest frame=none | another plate's frame | none |
| plate-icon-pool | icon=class frame=none | another plate's frame | none |
| plate-icon-pool | icon=role frame=none | another plate's frame | none |
| plate-icon-pool | icon=target frame=none | another plate's frame | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one parent compare a refresh while nothing moved; a move only when the plate's frame changed. Not proven offline: the game moving our frames to another unit frame in a fight (Plates/PlateGuild.lua's line already does that there), and what retail's plates do.
