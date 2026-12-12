# Switches that bring back what they turned off: each profile its own (fix card)
Fix: what a camera's switch (or a page's switch over several tabs) had turned off was kept once for all profiles, while the ticks are each profile's
Found by: checkup 2026-12-12
Code: Profiles/Profiles.lua: PROFILE_TABLES (groupKept), ns.ProfileTableShaped
Clients: both
Base: a71f3304

## Before / after
- Before: a camera turned off on one profile, one of its scenes off by hand; the same camera turned off (and on) on another profile; back on the first, on again turned on all its scenes, the one left off too.
- After: each profile remembers its own, so just the scenes that were on come back. Unit Frames' and the Style tabs' switches, which keep it in the same place, too.

## Who relies on the old behavior
(`python -I Tools/audit.py refs groupKept PROFILE_TABLES`, read.)
- Players: the one memory there was stays with the profile in use at the update. Another profile with a switch off then has none: on turns on all, as for one never kept.
- Other features: profile codes and backups carry it now, as they do the ticks; a code with one of the wrong shape is skipped (ns.ProfileTableShaped). "(changed)" doesn't look at the lists.
- Tests that encode it: none; cameratoggles and styletabgroupmatrix clear it themselves.

## States (the matrix)
One scene off by hand or none; between off and on: nothing, another profile and back, the same camera flipped there, or turned off there.
Test: Tools/offline/groupkeptmatrix.lua forever
Test: Tools/offline/groupkeptmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| group-kept | hand=one between=flipped | all on | as before |
| group-kept | hand=one between=offThere | all on | as before |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only those switches, only with more than one profile. Performance: one small table more copied at a profile switch.
