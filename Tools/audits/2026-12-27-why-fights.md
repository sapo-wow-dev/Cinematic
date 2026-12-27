# /cine why: the red box, a part's fight and who (fix card, B219)
Fix: a fight over a part of a frame (the minimap's clock) was missing from the red box and could push a real one out of it; and it said "Another addon" when none was found, or named the addon of a fight long over.
Found by: release review 2026-12-26 (the fight long over: this fix's matrix)
Code: UI/WhyList.lua: FightWords, Fill; UI/WhyChanges.lua: ns.NoteFight
Clients: both
Base: b890eac7

## Before / after
- Before: a part's fight isn't in the box. After: its frame is, once, with who; opened, its part is red too.
- Before: "2 more" counted lines the box hadn't shown a place for. After: only the frames it has no room for.
- Before: no addon found: "Another addon keeps changing it". After: "Something keeps changing it" (in English till the next release's translations).
- Before: a frame's new fight kept the name from one over 10 minutes ago. After: it starts with no name.

## Who relies on the old behavior
- ns.ChangesLately: UI/WhyList.lua only. The Log and Recent have lines of their own (ns.WhyMoment), unchanged.

## States (the matrix)
Who (being looked into, none found, named, none now but named in a fight long over) by which frames (a frame, a part, both, more than the box holds).
Test: Tools/offline/whyfightsmatrix.lua forever
Test: Tools/offline/whyfightsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| why-fights | frames=part | no red box | * |
| why-fights | frames=busy | * | * |
| why-fights | frames=five | * | * |
| why-fights | who=none | * | * |
| why-fights | who=again | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: words and lines in the /cine why window; what Cinematic does about a fight is unchanged.
