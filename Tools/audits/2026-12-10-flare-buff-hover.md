# Support: FlareUI's buffs hovered only near a shown icon (fix card)
Fix: FlareUI's buffs and debuffs, faded, came up with the mouse anywhere on their holder, which is as big as Max Buffs' whole grid: its empty part too
Found by: checkup 2026-12-10 (Support/FlareUI.lua:158, after e07546cc)
Code: Support/FlareUI.lua: NearShownAura; Frames.lua: ns.IsEntryHovered (rect case), ns.HOVER_ICONS
Clients: both
Base: 45a891a4

## Before / after
- Before: the mouse anywhere on the grid's rect brought the Buffs hover group up, the empty slots too.
- After: only on or within the buffs' hover pad (buffHoverPadX/Y, 20) of a shown icon. With no icon to read (no container, none shown), the rect as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs HOVER_BY_RECT FlareUI_Buffs IsEntryHovered`.)
- Players with FlareUI: hovering empty grid no longer brings the buffs up; on an icon or between icons it still does.
- Other features: the XP bar's rect hover (HOVER_BY_RECT, no HOVER_ICONS entry): unchanged. tickTables.WorldHover: unchanged.
- Other addons: FlareUI only.
- Tests that encode it: flarehover.lua (the mouse on an icon in the box, outside it, another frame on top): kept.

## States (the matrix)
Where the mouse is (an icon, between two, the empty grid, off it) x the icons (shown, made but hidden, none to read) x the frame under the mouse (world, another).
Test: Tools/offline/flarebuffhovermatrix.lua forever
Test: Tools/offline/flarebuffhovermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| flare-buff-hover | mouse=empty icons=shown focus=world | hovered | not |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low-medium: not proven in game that FlareUI's AuraContainer gives its aura frames as Lua children with a rect. If it doesn't, nothing is shown to read and the rect counts as before (no loss of the qd39c fix). Cost: asked only with the mouse inside the holder, a loop over the container's children (up to Max Buffs), no garbage.
