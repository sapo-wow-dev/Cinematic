# Mouseover: the stay time starts as the mouse leaves, with every frame up too (fix card)
Fix: with every frame Cinematic fades up, the mouse leaving one wasn't seen until the next timed pass, so its stay time started up to 5 seconds late
Found by: checkup 2026-12-12 (the code audit of 735f9a88); the user picked it
Code: Frames.lua: ns.HoverProbe
Clients: both
Base: f4633932^

## Before / after
- Before: since 735f9a88 the stay time counts from the first frames pass with the mouse off the row. The hover probe, which brings that pass as the mouse moves, gave up with nothing faded (the mouse can bring nothing up then), so with everything up the time started at the next timed pass: frames stayed up to 5 seconds too long. Seen only where every faded frame is up while you hover, one group holding them all, say.
- After: while the mouse was on a row at the last pass, the probe still looks, and the pass comes as the mouse leaves.

## Who relies on the old behavior
(`python -I Tools/audit.py refs HoverProbe FadedEntryCount`, every hit read.)
- Players: nobody. The early answer is there to save work while nothing is faded and the mouse is on nothing; kept.
- Other features: Core.lua's two callers only ask whether a pass is due.
- Other addons: none.
- Tests that encode it: hoverbox.lua and the inert plan's card (2026-12-03-inert-frames-camera.md) say nothing faded means no probe; still so with the mouse on no row.

## States (the matrix)
The mouse leaving a row, staying, coming on, or away; a frame faded or none; a unit frame part hidden or not; the page on or off.
Test: Tools/offline/hoverleavematrix.lua forever
Test: Tools/offline/hoverleavematrix.lua retail
Test: Tools/offline/hoverstaymatrix.lua forever
Test: Tools/offline/hoverstaymatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hover-leave | mouse=leaves faded=none parts=no page=on | no pass | pass |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more table look a mouse check with nothing faded; the probe's own work (bounding boxes, no garbage) only while the mouse was on a row. Not proven in game: the time with everything up (the times themselves were, runs q6ba2 and q673f).
