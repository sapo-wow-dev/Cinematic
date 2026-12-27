# Performance mode: Cooldown icons has its cost after a Detailed recording (fix card)
Fix: a Detailed recording names the Cooldown icons timer ns.UpdateReadyOnly, which its card didn't know
Found by: audit 2026-12-27
Code: ProfilerFeatures.lua: ns.ProfilePartCost
Clients: both
Base: ea4f7dc4

## Before / after
- Before: after a Detailed recording the Cooldown icons card said "Record on the Recording tab to see what it costs."
- After: it shows the cost, as after a usual recording. Where a recording has both names, one inside the other, it is counted once.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PERF_LEVERS perfCards perfCosts DrawPerf`, read every hit; ns.ProfilePartCost has one caller, DrawPerf.)
- Players: no saved setting.
- Other features: By feature already read both names (ns.ProfileFeature, ns.ProfileRollup): unchanged.
- Other addons: none.
- Tests that encode it: none. profilerlevercostmatrix.lua's cells (usual names) stay as pinned.

## States (the matrix)
The timer's names in the recording (usual, Detailed, both from an older recording without own times, both from a new one); where it sits (the update tick, another section, a section itself). And the real recorder, usual and Detailed.
Test: Tools/offline/profilerleverdeepmatrix.lua forever
Test: Tools/offline/profilerleverdeepmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| perf-card-detailed | names=deep | record first | 0.020 |
| perf-card-detailed | names=bothold where=section | 0.020 | 0.040 |
| perf-card-detailed | names=bothnew where=tick | 0.019 | 0.020 |
| perf-card-detailed | names=bothnew where=section | 0.019 | 0.039 |
| perf-card-detailed-real | recording=detailed | no figure | a figure |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the Performance mode tab's figures after a Detailed recording only.
