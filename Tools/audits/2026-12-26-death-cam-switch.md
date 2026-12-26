# The welcome shelf's Death Cam switch with Death Vision's page off (fix card)
Fix: switched on, nothing came on: Death Vision's page holds that camera
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: Profiles/ShowMe.lua: ns.ShowMeSwitch
Clients: both
Base: 51e3c0e1f53435e6d2c19846d51f380935f4f382

## Before / after
- Before: the switch stayed off.
- After: Death Vision's page comes on with it; Undo puts all of it back.

## Who relies on the old behavior
- Players: none.
- Other features: the welcome window's Undo.
- Tests that encode it: shelfswitches (it failed on this).

## States (the matrix)
Death Vision's page, the Death scene, Enable Visions.
Test: Tools/offline/deathcamswitchmatrix.lua forever
Test: Tools/offline/deathcamswitchmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| death-cam-switch-forever | page=off visions=on | off -> off, undo: as it was | off -> on, undo: as it was |
| death-cam-switch-retail | page=off visions=on | off -> off, undo: as it was | off -> on, undo: as it was |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with Death Vision off. Its dark and its banner come on with it, as their own switches say.
