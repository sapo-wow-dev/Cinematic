# Performance mode: the Plate names card shows its cost (fix card)
Fix: the Plate names card never had a figure: its timer runs inside another timed loop, where the card didn't look
Found by: audit 2026-12-27
Code: ProfilerPage.lua: DrawPerf; ProfilerFeatures.lua: ns.ProfilePartCost (new)
Clients: both
Base: 2c8da295

## Before / after
- Before: after any recording, Plate names said "Record on the Recording tab to see what it costs.", and the total under the intro left it out. (ns.PerfPaced's wrapper became the section, "loop PlateParts.lua:4998", with "Plate names" a part of it.)
- After: the card and the total have its cost, wherever in the recording the timer sits.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PERF_LEVERS perfCards perfCosts DrawPerf`, read every hit.)
- Players: no saved setting.
- Other features: By feature's roll-up (ns.ProfileRollup) is unchanged: its rows still add up to the total.
- Other addons: none.
- Tests that encode it: none. profilerfeatures.lua asks only that each card has a cost text.

## States (the matrix)
Each lever; its timer a section, a part of the update tick, a part of another section, both, absent, no recording; the switch at Full pace or Lighter.
Test: Tools/offline/profilerlevercostmatrix.lua forever
Test: Tools/offline/profilerlevercostmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| perf-card-cost | where=inside now=full | card record first, total record first | card 0.008, total 0.008 |
| perf-card-cost | where=inside now=lighter | card record first, total record first | card 0.008>0.004, total 0.004>0.004 |
| perf-card-cost | where=both now=full | card 0.020, total 0.020 | card 0.028, total 0.028 |
| perf-card-cost | where=both now=lighter | card 0.020>0.010, total 0.010>0.010 | card 0.028>0.014, total 0.014>0.014 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the Performance mode tab's figures only. The newest saved recording (forever-1797626167) has the shape pinned as where=inside.
