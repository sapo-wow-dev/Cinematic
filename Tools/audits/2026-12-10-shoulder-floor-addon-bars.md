# Shoulder Cam: the followed frames' floor counts an action bar addon's bars and the vehicle bar, and only frames that go down (fix card)
Fix: with Frames follow you on and Vertical offset dropping the frames, the floor (the top of the bottom action bars plus Lowest point) read only the game's bars and FlareUI's; with Bartender4, ElvUI or EllesmereUI hiding the game's bars, or in a vehicle, it was the screen's bottom or the game's lower bars, and the frames could drop over the addon's or vehicle's bar. And the room was read off the lowest followed frame even when that one sits on a nameplate and doesn't go down with the drop, so the floor didn't hold
Found by: checkup 2026-12-10 (1c4de394)
Code: Camera/ShoulderCam.lua: drive.tilt.BARS, BAR_ROWS, NOT_BARS (new), BarTop (new), BarsTop, Lowest, Carries (new, by Mover)
Clients: both
Base: 996c4c7e

## Before / after
- Before: Bartender4/ElvUI/EllesmereUI's bars (the game's hidden), or a vehicle's bar: the frames went down to the screen's bottom (or the game's own bars' top) plus Lowest point, over those bars. A followed frame on a nameplate lower than the rest (Forever's PRD can be): the room came from it, too small at first, then growing with the drop, so the moved frames could go under the floor.
- After: the floor is the highest top of every bottom action bar shown: the game's, OverrideActionBar (a vehicle's), and the bars any Support file names for the Main bar, Bottom left and Bottom right rows (ns.rowStandIns), not a vehicle leave button's holder those rows also name. The room comes from the lowest frame that goes down with the drop (moved itself or riding on one that is), not one on a nameplate.

## Who relies on the old behavior
(`python -I Tools/audit.py refs BarsTop shoulderCamFramesFloor drive.tilt.Room tilt.Lowest rowStandIns`, read every hit.)
- Players: those with an action bar addon or in a vehicle with Vertical offset over 0 and Frames follow you on: the frames now stop higher (over the bars they see). Players with the game's bars or FlareUI's, the frames on the screen: unchanged.
- Other features: ns.GetShoulderCamDebug's followLowest/followLowestName (drive.tilt.Lowest): now the lowest frame that carries the drop, what the floor reads. Keep the shoulder when selecting yourself reads ns.rowStandIns.player/target: untouched (read only here).
- Other addons: Support/Bartender4.lua, ElvUI.lua, EllesmereUI.lua, FlareUI.lua, DaylightUI.lua rows mainbar/bottomleft/bottomright: read, not changed. DaylightUI names each button (36): all read. Dominos has no Support file: not covered.
- Tests that encode it: Tools/offline/shoulderheight.lua's floor checks (boxes with no anchor: carry the drop; no addon rows offline): unchanged, pass. Dev/ShoulderCamTest.lua's floor step compares the drop with tilt.BarsTop() and d.followLowest: reads the new values the same way. Dev/RollSpotTest.lua: its own BarsTop (CenterPanels), not this one.

## States (the matrix)
The game's bars shown or hidden; an action bar addon's bars (none, FlareUI, Bartender4, ElvUI, EllesmereUI, by their Support files' names, the vehicle leave holders shown high); the vehicle bar up or not; the lowest followed frame on the screen or on a nameplate; the drop already on the frames 0 or 50.
Test: Tools/offline/shoulderfloormatrix.lua forever
Test: Tools/offline/shoulderfloormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-floor | addon=bartender vehicle=off | * | floor=100 room=150 |
| shoulder-floor | addon=elvui vehicle=off | * | floor=100 room=150 |
| shoulder-floor | addon=ellesmere vehicle=off | * | floor=100 room=150 |
| shoulder-floor | vehicle=on | * | floor=130 room=120 |
| shoulder-floor | gamebars=hidden addon=none vehicle=off lowest=plate | * | floor=0 room=250 |
| shoulder-floor | gamebars=shown addon=none vehicle=off lowest=plate | * | floor=60 room=190 |
| shoulder-floor | addon=flareui vehicle=off lowest=plate | * | floor=100 room=150 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Frames follow you with Vertical offset over 0 (a drop), and only with an action bar addon's bars, a vehicle's bar, or a followed frame on a nameplate lowest. Pinned: the game's and FlareUI's bars with the frames on the screen unchanged, both clients. Not proven offline: the addons' real bar frames' GetTop/GetBottom and IsVisible in game (a bar shown with no buttons, an addon bar moved up a side with its bottom still in the lower half would count); Dominos (no Support file); whether Forever's PRD on its nameplate is ever the lowest followed frame. The floor is read each follower look with a drop; at rest (followRest.Same doesn't watch the bars) a bar shown or hidden is picked up at the next look, REST_LOOK 0.25 s or SLEEP_LOOK 1 s on, then eased: not worth a hook.
Performance: per follower look with a drop (every frame while it eases, then each 0.25-1 s): the 3 rows' names, one _G lookup and IsVisible each, two edge reads per shown bar (DaylightUI: up to 36 buttons); Lowest asks Hangs per followed frame (kept for the look, a walk only after a move). No tables, no strings, no closures: no garbage.
