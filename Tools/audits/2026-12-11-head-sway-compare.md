# Shoulder Cam: a Head Sway slider put back owes no reload (fix card)
Fix: a Head Sway slider dragged away and back to the loaded value still counted as changed (exact float compare)
Found by: checkup 2026-12-11 (8e048f13..b8ef32a2)
Code: Camera/ShoulderCam.lua: SwayValueChanged (ns.HeadSwayReloadOwed, the tab's "in use" notes)
Clients: forever
Base: 3e764180

## Before / after
- Before: on WoW Forever, drag "Standing still" (0.30) away and back: the tab still said "1 setting changed", the gold dot and "in use: 0.30" stayed, and closing the settings asked for a reload. The slider saves floor(v / step + 0.5) * step, 0.30000000000000004, not the 0.3 the load wrote.
- After: a value within a millionth of what the load wrote reads unchanged: no reload owed.

## Who relies on the old behavior
- Players: unreleased (Head Sway, dc968005 on).
- Other features: ns.HeadSwayReloadOwed (the Reload box, ns.CheckHeadSwayReload), the tab's per-slider "in use" note: both read SwayValueChanged.
- Other addons: none.
- Tests that encode it: Tools/offline/headsway.lua (whole steps: 3.5 -> 4 -> 3.5, 25 -> 30): unchanged.

## States (the matrix)
The slider (Standing still 0.05 steps, Dead zone 0.005, Strength 0.1), the saved value now: the same, the same as the slider saves it, a step away, gone. Forever only (no Head Sway on retail).
Test: Tools/offline/headswaycomparematrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| head-sway-compare | slider=standing now=slider-same | owed 1 | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one compare. A real change of less than a millionth can't come from a slider (its smallest step is 0.005).
