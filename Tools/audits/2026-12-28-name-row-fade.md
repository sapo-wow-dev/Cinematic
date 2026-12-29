# A kind's names fading: only that kind's plates (fix card)
Fix: a names row fading redid every plate on each tick, also with no plate of its kind up.
Found by: audit 2026-12-28 (the profiler recording of 15:36, Tools/perf/reports/forever-2026-12-28-1536.md)
Code: Effects.lua: ns.UpdatePlates, ns.plates.MarkNameRow
Clients: both
Base: f51b2fc9

## Before / after
- Before: nothing a player sees; every plate done again for 1.5 s each time a row went up or down.
- After: the same fade on that kind's plates; none up, the row is at its end at once. ns.perfOld.nameFadeAll: as before.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: the target, mouseover, group and Service NPCs rows can touch any plate: every plate, as before.
- Other addons: nameplate addons get the same alphas.
- Tests that encode it: platefadeonly, platefadestepmatrix, plateloadsnap, targetplatename (kept).

## States (the matrix)
whose row, its kind's plates up or none, on or off, alone or with your target's plate fading too; after every tick every plate done again must change nothing.
Test: Tools/offline/namerowfadematrix.lua forever
Test: Tools/offline/namerowfadematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a plate of the kind that appears within 1.5 s of its row going up, with none there before, shows its name at once and not partway through the fade.
