# Range Vision: each spell's ranges kept till your spells or talents change (fix card)
Fix: any button changing on the bars asked the game for every attack's name and ranges again, a new table each.
Found by: audit 2026-12-28 (the profiler recording of 15:36, Tools/perf/reports/forever-2026-12-28-1536.md)
Code: Visions/RangeHint.lua: SpellInfo, IsHarmful, Yards.kept
Clients: both
Base: f51b2fc9

## Before / after
- Before: nothing a player sees; the garbage and time of a look at the bars.
- After: the same answers, asked once a spell; forgotten as spells or talents change and as it wakes. An answer not whole or not plain is never kept. ns.perfOld.rangeKept: as before.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: Auto's attack, the too-close check, the marks (same answers).
- Other addons: none.
- Tests that encode it: rangespellmatrix, rangevisionevents, rangehint, rangetooclosematrix (kept).

## States (the matrix)
what changed (nothing, a talent, a rank, a spell learned, learned after the bars, one taken off), asleep through it or not, in a macro or on a button.
Test: Tools/offline/rangekeptmatrix.lua forever
Test: Tools/offline/rangekeptmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a range the game changes with no spell or talent event would stay as it was till the next one. None known.
