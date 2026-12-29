# Inspect explains the XP and reputation bars by the wrong rows in gamepad mode (fix card)
Fix: in gamepad mode Inspect (/cine why) and its window went by Menus & Info's Experience and Reputation rows, not the Gamepad page's
Found by: read in the code (B204), 2026-12-26
Code: UI/Why.lua: RowCounts (new), RowItem
Clients: forever
Base: d74c3a2a

## Before / after
- Before: the reasons, the link and Always show were those of a row that does nothing in gamepad mode.
- After: those of the Gamepad page's row, which the bars go by there.

## Who relies on the old behavior
- Players: none: the old reasons were wrong.
- Other features: the /cine why list files the two bars under Gamepad in gamepad mode (RowKey).
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
The bar's slot, gamepad mode, which bar is in the first slot; two frames with one row as a control.
Test: Tools/offline/whystatusbarsmatrix.lua forever
Test: Tools/offline/whystatusbarsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| why-status-bars | client=forever frame=CinematicStatusSlot1 pad=on main=xp | xp @HUD:interface | gamepadxp @Gamepad |
| why-status-bars | client=forever frame=CinematicStatusSlot1 pad=on main=rep | rep @HUD:interface | gamepadrep @Gamepad |
| why-status-bars | client=forever frame=CinematicStatusSlot2 pad=on main=xp | rep @HUD:interface | gamepadrep @Gamepad |
| why-status-bars | client=forever frame=CinematicStatusSlot2 pad=on main=rep | xp @HUD:interface | gamepadxp @Gamepad |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Inspect's words and links, on those two bars. Retail as before.
