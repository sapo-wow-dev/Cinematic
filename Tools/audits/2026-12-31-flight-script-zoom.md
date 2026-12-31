# A Flight script of yours keeps its zoom (fix card)
Fix: taking off from an indoor flight master with the Indoors camera on replaced your script's opening zoom
Found by: release review (v2.1.82's, 2026-12-30)
Code: Camera/CameraScripts.lua: STEP.zoom, ns.CameraScriptHome
Clients: both
Base: c30b1389

## Before / after
- Before: a script that zooms to 22 yards flew at your 15.
- After: to a set distance: left alone; from your distance: counted from your outdoor one; no zoom: your distance, as now.

## Who relies on the old behavior
- Players: new in v2.1.82 (50d5ad3c); nobody relies on it.
- Other features: the built-in flight camera has run no zoom by then. RP walk and auto-run aren't Flight: unchanged.
- Other addons: none found.
- Tests that encode it: indoorcam's taking off scenes, all kept.

## States (the matrix)
Taking off inside or outside, the script's first step.
Test: Tools/offline/flightscriptzoommatrix.lua forever
Test: Tools/offline/flightscriptzoommatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| flight-script-zoom | from=inside script=set | * | 22, 22, 15 |
| flight-script-zoom | from=inside script=yours | * | 20, 20, 15 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: camera only.
Cost: two fields written a zoom step, a few compares at takeoff.
