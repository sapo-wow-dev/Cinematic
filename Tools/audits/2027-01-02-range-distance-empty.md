# Range Vision: Distance's page is never left empty (fix card)
Fix: with Distance > More open, Reset page (or a profile without that distance) left nothing under the picture
Found by: audit 2027-01-02
Code: Visions/RangePage.lua: DistanceDeep, MoreOpen
Clients: both
Base: 4ae6b35a

## Before / after
- Before: Nameplate > Distance > More, then Reset page: the page under the picture was empty till you pressed the < by its name.
- After: More closes by itself and Show is there.

## Who relies on the old behavior
- Players: none, the group isn't released (ab07b267).
- Other features: search can open a place's side in that More: with its distance off it opens at Show instead of nothing.
- Other addons: none.
- Tests that encode it: rangedistancepage, rangepage: kept.

## States (the matrix)
The place, More open or not, an icon beside it, what changed under it (nothing, Reset, another profile, Show Off, another Show), and Show picked again after.
Test: Tools/offline/rangedistanceemptymatrix.lua forever
Test: Tools/offline/rangedistanceemptymatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-distance-empty | more=open change=reset | * | Show |
| range-distance-empty | more=open change=profile | * | Show |
| range-distance-empty | more=open change=off | * | Show |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only which of two cards shows.
