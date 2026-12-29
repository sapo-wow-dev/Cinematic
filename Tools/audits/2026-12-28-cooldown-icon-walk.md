# The Cooldown Manager's icons: from the bar's own list (fix card)
Fix: the search for a bar's shown icons went through every icon's parts, 3 deep, about 10 times a second in fights.
Found by: audit 2026-12-28 (the profiler recording of 15:36, Tools/perf/reports/forever-2026-12-28-1536.md)
Code: Frames.lua: EachCooldownIcon, ns.VisitCooldownIcon, ready.Hook, ready.LookAt
Clients: both
Base: f51b2fc9

## Before / after
- Before: nothing a player sees; ~1 ms each time for the ready icons, the flash look, and all bars again for each bar laid out.
- After: the same icons, from the list the game keeps of those in use, the hidden ones skipped. The flash's 0.1 s look goes over the icons left to it only; a bar laid out hooks that bar's icons. ns.perfOld.cdmWalk: as before.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: ready icons, flash, numbers, ring, both/missing, centering (all take the icons in any order).
- Other addons: a bar with no list of its own (none) keeps the old search.
- Tests that encode it: cooldowngrid, cooldownnever, cdmbarlayoutmatrix, cdmlayouthook, readyflashbuffmatrix (all kept).

## States (the matrix)
the bar's list (GetNextActive, EnumerateActive, none), the icon (shown, hidden, released, another spell), all or shown only; for the flash: hooked or not, there from the start or added later, the other bar's icon hooked or not, shown or hidden.
Test: Tools/offline/cdmwalkmatrix.lua forever
Test: Tools/offline/cdmwalkmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a part of another addon's inside one of the game's bars, not in its list, is no longer taken for an icon. Not proven offline: the game's own list in a fight (the fight run).
