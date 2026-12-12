# Roll Vision: Dock goes back to where you had it (fix card)
Fix: Dock always put Roll Vision at Popup location Right, even if it was at Down or Left before Detach; the button changed the real setting in the welcome window's demo; an open settings page kept showing the old Popup location
Found by: checkup 2026-12-11; the user picked "Roll dock button" to be fixed
Code: Visions/RollWindow.lua: ns.RollDockToggle, Layout, DEFAULTS.rollDockPlace
Clients: both
Base: cbc988ae

## Before / after
- Before: Detach at Down or Left, then Dock: Right. A click in the welcome window's demo detached or docked your real Roll Vision. Popup location on an open page stayed as it was.
- After: Dock goes back to the Popup location from before Detach, also after a profile switch; Right if none is known (Separate window picked on the page). No button in the demo. An open page shows the new choice.

## Who relies on the old behavior
(`python -I Tools/audit.py refs RollDockToggle rollPlace rollDemoSpot`, read.)
- Players: none on a release: the button came in 56aefde9, not released.
- Other features: ShowMe.lua's demo (sets ns.rollDemoSpot only while it runs). The new setting rollDockPlace is kept only while detached: Dock puts it back to its default, so a profile doesn't read (changed) for it.
- Other addons: none.
- Tests that encode it: Tools/tests/roll-spot.md Q17 (below). Dev/RollSpotTest.lua's dock step starts at Right, so its Right still holds.

## States (the matrix)
The place before (Down, Right, Left, Separate with none known); Detach, Dock, Dock after a profile switch, the open page, the demo, after the demo.
Test: Tools/offline/rolldockmatrix.lua forever
Test: Tools/offline/rolldockmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| roll-dock | before=down act=dock | right | down |
| roll-dock | before=down act=profile | right | down |
| roll-dock | before=left act=dock | right | left |
| roll-dock | before=left act=profile | right | left |
| roll-dock | act=page | page not told | page told |
| roll-dock | before=down act=demo | button shown, separate | button hidden, down |
| roll-dock | before=right act=demo | button shown, separate | button hidden, right |
| roll-dock | before=left act=demo | button shown, separate | button hidden, left |
| roll-dock | before=apart act=demo | button shown, right | button hidden, separate |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/tests/roll-spot.md | Q17 | Dock goes back to Right | Dock goes back to the place before Detach, Right if none is known | 2026-12-11, in the checkup's question on which smaller findings to fix: "Roll dock button" |

## Risk
low: per click, only Popup location. Not proven offline: the button's look in the demo, and the page changing while it's open, in game.
