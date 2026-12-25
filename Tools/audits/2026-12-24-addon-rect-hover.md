# Frames: an addon's frame that lets the mouse through is hovered by its rect (fix card)
Fix: the mouse on another addon's frame that lets the mouse through brought neither it nor its Hover Group up (B156)
Found by: player case (Discord, 2026-12-24, Vital Frame in the action bars' group)
Code: Frames.lua: ns.HoverByRect (new), ns.IsEntryHovered, tickTables.WorldHover, FocusOnly, ProbeKind, RectFocus; Support/*: noRectHover rows
Clients: both
Base: 4851e919

## Before / after
- Before: hovering such a frame does nothing; hovering the rest of its group brings it up.
- After: hovering its area brings it and its group up, when nothing else has the mouse.

## Who relies on the old behavior
- Players: some supported addon frames never came up under the mouse and now do. No saved setting changes. The way out is as ever: its group Off, or Mouseover off.
- Other features: the hover pass, the mouse-move probe and Inspect all ask ns.IsEntryHovered or tickTables.Hovered, which now share one answer.
- Other addons: frames listed in ns.HOVER_BY_RECT (FlareUI, TomTom, the XP bar stand-ins) keep their own branch, unchanged.
- Tests that encode it: hoverbox.lua, flarehover.lua, flarebuffhovermatrix.lua, xprepbars.lua: none changed.

## States (the matrix)
Whose frame, how it's built, where the mouse is, what the game says is under it. Each cell also checks that the pass, the main check and the probe agree.
Test: Tools/offline/addonrecthovermatrix.lua forever
Test: Tools/offline/addonrecthovermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| addon-rect-hover | whose=hand built=through mouse=on under=world | not | hovered |
| addon-rect-hover | whose=hand built=hiddenpart mouse=on under=world | not | hovered |
| addon-rect-hover | whose=row built=through mouse=on under=world | not | hovered |
| addon-rect-hover | whose=row built=hiddenpart mouse=on under=world | not | hovered |
| addon-rect-hover | whose=ingame built=through mouse=on under=world | not | hovered |
| addon-rect-hover | whose=ingame built=hiddenpart mouse=on under=world | not | hovered |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: players with a supported addon whose frames let the mouse through may see them come up on hover. Left out: cursor, crosshair and proc alert rows, frames moving with the cursor, frames over half the screen, holders of parts that take the mouse. Not proven offline: which real frames each addon makes (the game run logs the loaded ones), and retail in game.
