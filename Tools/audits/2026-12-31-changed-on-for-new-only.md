# Profiles: (changed) only for your own changes (fix card)
Fix: an untouched built-in profile said (changed) for players from before a card that's on for new installs only
Found by: release review (v2.1.82's, 2026-12-30)
Code: Profiles/Profiles.lua: KeptOff, IdleKept
Clients: both
Base: c30b1389

## Before / after
- Before: (changed), from what the update itself kept off.
- After: as it came.

## Who relies on the old behavior
- Players: one from before with one such card off and others of its list on still sees (changed); all of a list off by hand can't be told apart. First installs of v2.1.78 to v2.1.81 still see it.
- Other features: the Profiles page's row and /cine debug changed only. No setting is written.
- Other addons: none found.
- Tests that encode it: enemynamestart, followhudkeep: kept.

## States (the matrix)
The profile, a player from before or new, what's off.
Test: Tools/offline/nearlevelupdate.lua forever
Test: Tools/offline/nearlevelupdate.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| changed-on-for-new | profile=Blank Slate player=before has=kept-off | (changed) | as it came |
| changed-on-for-new | profile=Blank Slate player=before has=near-level-off | (changed) | as it came |
| changed-on-for-new | profile=Balanced player=before has=kept-off | (changed) | as it came |
| changed-on-for-new | profile=Balanced player=before has=near-level-off | (changed) | as it came |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a word on one page. A later on-for-new list has to be added there too.
Cost: with the Profiles page drawn, one base worked out once a profile and two dozen lookups a card, only if one of these differs.
