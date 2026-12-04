# Tooltips Style: the health bar takes General's Bar shape with every tooltip look the game's (fix card)
Fix: with the Tooltips page on and every look of its own the game's, the page counted the health bar as the game's (BarDressed) and left it square, though General's Bar shape (a theme's, or picked) was a shape
Found by: release review 2026-12-03 (v2.1.40); the user picked "fix findings first"
Code: Style/TooltipStyle.lua: BarDressed
Clients: both
Base: 19c09857

## Before / after
- Before: a bar shape on General (bevel, chisel, soft, capsule) left the tooltip's health bar square unless some tooltip look was changed too.
- After: the tooltip's health bar takes the shape, as the other bars do. Square: the page still costs what off does.

## Who relies on the old behavior
- Players: nobody chose it: every other thin bar takes General's shape.
- Other features: inert-misc-styles (on at the game's = no hooks) unchanged: its logins keep the square default.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
The Tooltips page on, every tooltip look the game's, General's Bar shape square or bevel.
Test: Tools/offline/inertmiscstylematrix.lua forever
Test: Tools/offline/inertmiscstylematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tooltip-bar-shape | shape=bevel | game | dressed |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one compare in a kept answer (asked again only on a settings change). Players with a shaped theme and the Tooltips page on now get its hooks (as with any look changed). Not proven offline: the mask drawn on the bar in game.
