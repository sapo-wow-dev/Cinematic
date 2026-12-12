# Hover: the full stay time, and each group's own (card for a new feature)
Fix: frames faded up to 1.5 seconds before the stay time set; and each mouseover group can have a time of its own (735f9a88)
Found by: checkup 2026-12-12 (the matrix against v2.1.55: the commit had no card)
Code: Frames.lua: ns.HoverProbe and the stay's end
Clients: both
Base: 735f9a88^

## Before / after
- Before: with the mouse at rest (pace=calm) the time counted from the last check with the mouse on, so 3 seconds could be 1.5 or 2. A group's own time wasn't read.
- After: it counts from the mouse leaving, and a group's own time wins for its frames; one in two groups stays for the longer.

## Who relies on the old behavior
- Players: everyone's frames stay up a little longer, told in the commit's subject. No saved setting changes; nobody has a group time yet.

## States (the matrix)
The page's time, a group's own (none, 0, 10, 40), a frame in one group or two, the group on or off, CineMode or not, the mouse at rest or quick. Every cell is pinned.
Test: Tools/offline/hoverstaymatrix.lua forever
Test: Tools/offline/hoverstaymatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hover-stay | where=cine pace=calm | * | * |
| hover-stay | where=cine group=on pace=quick | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: times only. Seen in game on retail (q6ba2) and the slider on Forever (q673f); not the early fade's fix on Forever.
