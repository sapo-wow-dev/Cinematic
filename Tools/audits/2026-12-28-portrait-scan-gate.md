# 3D portrait search: made again only as a unit frame changed (fix card)
Fix: PortraitModels.lua searched every unit frame, three levels down, each scan round. Now a round first compares how many children each frame of the last search has; all the same, no search.
Found by: /perf 2026-12-28 (forever-1798382461: scanner 5, 0.726 ms a round)
Code: PortraitModels.lua: ns.ScanPortraitModels, Unchanged, Same, Note
Clients: both
Base: 64ed89e4

## Before / after
- Before: a new model found at the next round.
- After: the same, as it moves a count. One model swapped for another between two rounds moves none: found by the twelfth round (about a minute).

## Who relies on the old behavior
- Forever 3D Portraits and any addon with a model in a unit frame.
- ns.CountPortraitModels (the addon kit): still a full search, never gated.
- The whole scan (login, a setting): always searches.

## States (the matrix)
a model at each depth, on a target, party member and boss; a new party member; a unit frame made later; a fight's edge (ns.ReachEpoch); a swap; a frame that won't answer; a secret count; the old way (ns.perfOld.portraitWalk).
Test: Tools/offline/portraitmodels.lua

## Meant to change
The swap's delay above. The turning replay's work in this search, login included: 13,264 to 5,335 samples (60% less).

| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| portrait-scan-gate | came=swapped | round 1 | round 12 |

## Risk
low. Not proven: the ms in the game, and whether a frame's child count there moves for every model an addon adds.
