# Damaged gear figure: Menus & Info's Show in switch lets it go (fix card)
Fix: the durability Show in row (new 2026-12-10, e67e9aca/bfa485cd) had no groups, so its section switch didn't reach the figure's fade group (misc)
Found by: release review 2026-12-10 (v2.1.50)
Code: Frames.lua: COMBAT_SHOW's durability row (read by ns.ShowInSectionOn)
Clients: both
Base: b24761d8

## Before / after
- Before: with Menus & Info's Show in switch off, the micro menu, bags and info bars were let go (the game's own look), but CineMode still faded the damaged gear figure.
- After: the figure is let go with the rest of the section, as every other row of a section that's off ("page switch gates all").

## Who relies on the old behavior
(`python -I Tools/audit.py refs ShowInSectionOn DurabilityFrame showInInterface`, every hit read.)
- Players: only one who turned Menus & Info's Show in off and still wants the figure faded; the row is two commits old and unreleased.
- Other features: the row's groups are also read by the frame-force keys (RefreshFrameForce, RowUp), the rule pass (shown[GROUP_KEY.misc], as for its frames), FadesSomething and the row-of-entry lookup: the quests row has frames and groups the same way. misc holds only DurabilityFrame.
- Other addons: Support/DaylightUI.lua (parents the frame), Support/ForeverImmersion.lua (its zonetext row names the frame): neither reads the section map.
- Tests that encode it: Tools/offline/durabilitypage.lua (passes, unchanged), Tools/offline/flarehover.lua (stubs ShowInSectionOn), Dev/FavStarsTest.lua (the player section only). None pinned the old cell.

## States (the matrix)
The figure's group (misc) and a neighbor in the same section (micro), the Game Frames switch (handleFrames) on/off, Menus & Info's Show in switch (showInInterface) on/off, client.
Test: Tools/offline/durabilitysectionmatrix.lua forever
Test: Tools/offline/durabilitysectionmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| durability-section | group=misc gameFrames=on section=off | handled | let go |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with Menus & Info's Show in off, on a row not yet released; the other 7 cells per client unchanged. Not proven offline: the figure's alpha in game with the section off (the frame pass's GroupHandled path is the one the matrix calls).
