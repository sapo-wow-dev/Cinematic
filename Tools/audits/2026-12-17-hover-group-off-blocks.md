# Hover Groups: a group turned Off stops the mouse bringing its frames up (fix card)
Fix: A frame in a group that is turned Off still came up under the mouse (a player turned the Quest tracker group Off and the tracker kept coming up).
Found by: player case (Discord, "even when i toggle off, the features keep showing in mouseover", 2026-12-17)
Code: Frames.lua: tickTables.Hovered, ns.HoverRowBlocked, the out-of-CineMode unit parts hover
Clients: both
Base: HEAD while it's staged

## Before / after
- Before: Off only stopped a group's own events, its reach and the frames it adds to others. The mouse on a frame brought that frame up whatever its groups said.
- After: the mouse brings nothing up for a frame that is in groups and every one of them is Off. A frame in no group (a deleted group's) comes up on its own as before. Off and On: On wins. A group whose Show in row says "not here now" does not block (as the old When did); only Off blocks. Page off is unchanged (already all off).

## Who relies on the old behavior
- Players: anyone with a group Off and its frames still wanted by the mouse. That is the declared change; the group's own On/Off button now says "Off: the mouse won't bring its frames up."
- Other features: tickTables.Hovered is asked by the pass and every probe (ns.HoverProbe), so both agree. The held rows (HoverRowHold) are only fed by hovered rows.
- Other addons: none.
- Tests that encode it: hoverstaymatrix (group=off pins changed, below).

## States (the matrix)
Group state on, Off, deleted, in none, Off and On; page on/off; both clients.
Test: Tools/offline/hoverwhenmatrix.lua forever
Test: Tools/offline/hoverwhenmatrix.lua retail
Test: Tools/offline/hoverpagematrix.lua forever
Test: Tools/offline/hoverstaymatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hover-stay | group=off setup=alone | * | rest=down tracker=0 a=0 b=0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/hoverstaymatrix.lua | group=off setup=alone pins | the tracker still comes up (or held by the flight) | it stays down | the user's report and "if only a group is disabled, then mousing over that group's frames must not bring them up" (2026-12-17) |

## Risk
low: only a group turned Off, by the player, is affected. Not proven offline: the real game's mouse focus (a kit step in game).
