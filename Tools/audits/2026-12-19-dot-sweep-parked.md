# Nearby Dots: searches again with the minimap parked (fix card)
Fix: on WoW Forever, Nearby Dots never brought the minimap up for ore or herbs since v2.1.61 (B96).
Found by: player case 2026-12-18
Code: UI/NodeSweep.lua (cursor.NotReady, MouseOnSpot, QuestTracking, Begin, End, questLook.Due), Frames.lua (ns.ParkFullSize), Core.lua (logout)
Clients: forever
Base: HEAD

## Before / after
- Before: the faded minimap is parked off the screen and the search refuses to run there, so no dot ever brings it up.
- After: the search runs from there. While it has the map, the Tracking menu's Track Quest POIs is off (else a quest area's edge shows at your pointer), and the quest area reveal keeps its last answer instead of asking.

## Who relies on the old behavior
- Quest areas vanishing until a reload (B75, the reason the map is parked): no quest blob setter is written here.
- Quest area reveal (C_Minimap.IsInsideQuestBlob): false with the tracking off, so it isn't asked then.
- Ore, herb and treasure reveals, the found dot's ping and name: only nodes bring the map up from a search; quest marks never did.
- Switch Find Herbs and Find Minerals: waits while a search runs, as before.
- Hover: the mouse over the parked map's own spot still counts.
- Your tracking: put back after each search and before a /reload or logout.

## States (the matrix)
Map parked, in place or shrunk; mouse on its spot or away; Track Quest POIs on or off; in a fight or not.
Test: Tools/offline/sweepparkmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| dotsweep-parked | map=parked mouse=away quest=on fight=no | * | sweeps; tracking during off, after on; map back where it was; area look during waits, after asked |
| dotsweep-parked | map=parked mouse=away quest=off | * | sweeps; tracking during off, after off; map back where it was; area look during asked, after asked |
| dotsweep-parked | map=parked mouse=away quest=on fight=yes | * | sweeps; tracking during off, after on; map back where it was; area look during waits, after asked |
| dotsweep-parked | map=inplace mouse=away quest=on fight=yes | * | sweeps; tracking during off, after on; map back where it was; area look during waits, after asked |
| dotsweep-parked | map=parked mouse=onspot | * | no sweep: the mouse |
| dotsweep-parked | map=inplace mouse=away quest=on fight=no | * | sweeps; tracking during off, after on; map back where it was; area look during waits, after asked |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: everyone with Nearby Dots on Forever, every few seconds while the map is faded. In game (q7ba0): the arc gone, the tracking put back, areas the same, no errors. Not proven in game: the area reveal's wait (added after that run), a fight starting mid-search, other addons reacting to the tracking changes, retail.

Later the same day: the fight exception was removed (a search in a fight left Track Quest POIs on and the arc showed, the user's report). In game (q5803): the switch works in a fight, nothing blocked, no arc in 3 shots.
