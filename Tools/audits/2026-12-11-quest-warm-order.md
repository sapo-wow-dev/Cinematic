# Minimap quest widths: the sweep's settings asked before the client's API (fix card)
Fix: WarmWanted asked ns.CanCursorSweepMinimap() (the sweep API's presence, the answer state, cursor.Can) before the two settings reads, on every quest log, group, fight's end and login event, for players with the sweep off too (809beccf)
Found by: checkup 2026-12-11 (nit)
Code: UI/NodeSweep.lua: WarmWanted
Clients: both
Base: 5b9ac46e

## Before / after
- Before: with Nearby ore, herbs and treasure off (or the Minimap page off), each listed event still read the sweep API's six fields before the settings said no.
- After: the settings first; with them off, no API read. With them on, the same reads as before. A pure reorder of two side-effect-free tests: same answer in every state.

## Who relies on the old behavior
(`python -I Tools/audit.py refs WarmWanted CanCursorSweepMinimap`)
- Players: none (same answer).
- Other features: WarmStep and WarmQuestWidths only test `not WarmWanted()`.
- Other addons: none.
- Tests that encode it: questwarmmatrix, questwarmtimersmatrix (kept unchanged).

## States (the matrix)
The quest-warm matrices' own: sweep settings on/off, the client's sweep API, asked or not, the events.
Test: Tools/offline/questwarmmatrix.lua forever
Test: Tools/offline/questwarmmatrix.lua retail
Test: Tools/offline/questwarmtimersmatrix.lua forever
Test: Tools/offline/questwarmtimersmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: no answer changes. Cost: saves one ns.CanCursorSweepMinimap() (a few table reads) per listed event for players with the sweep off; nothing added.
