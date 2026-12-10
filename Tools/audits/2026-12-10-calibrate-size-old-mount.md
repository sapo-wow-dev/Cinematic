# Shoulder Cam: the Calibrate tab shows an older mount measurement's size (fix card)
Fix: a mount measured before mounts had two sides (one factor, no sides) showed an empty Size box on the Calibrate tab, in white
Found by: release review 2026-12-10 (v2.1.50)
Code: Camera/ShoulderCalibrate.lua: the Calibrate tab's Refresh (a measured row's size)
Clients: both
Base: 85db0134

## Before / after
- Before: the row of a mount you measured before 2.1.x's per-side mounts had an empty Size box, though the camera uses that measurement on both sides (ShoulderCam.lua's ScaleOf, shoulderCamScales["mountN"]). Before bca0feaa (unreleased) the table showed its factor.
- After: the box shows that factor, on either side. Forms and mounts measured per side are unchanged (a side with no measurement stays empty: the mount's one factor there is the other side's).

## Who relies on the old behavior
(`ns.shoulderCalibrateRows`, `sizeBox`: read every hit.)
- Players: those with a mount measured before per-side mounts; the table is unreleased (bca0feaa).
- Other features: none read the box's text; typing in it is unchanged (a typed size still wins).
- Other addons: none.
- Tests that encode it: Dev/ShoulderCamTest.lua reads the rows (no pin on an unsided mount); no offline test drove the tab before this card's.

## States (the matrix)
The kind of measurement (a form; a mount with one factor and no sides; a mount with both sides, the right only, the left only) and the camera's side (right, left), client.
Test: Tools/offline/calibratesizematrix.lua forever
Test: Tools/offline/calibratesizematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| calibrate-size | kind=mountold | size= | size=0.8 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one row kind on a tab few open; the other 8 cells per client unchanged. Not proven offline: the box's look in game (the stand-in's IsVisible and HasFocus are forced for the cell).
