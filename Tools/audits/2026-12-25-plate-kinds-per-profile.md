# Nameplates: a kind's own values and Yours belong to their profile (fix card)
Fix: a kind of plate's own values and the look kept as Yours were one for all profiles.
Found by: release review v2.1.74
Code: Profiles/Profiles.lua: PROFILE_TABLES, AgainstDefaults, ns.ProfileTableShaped; Plates/PlatePageMore.lua: YoursKept
Clients: both
Base: c497b79c

## Before / after
- Before: sizes set for enemies on one profile showed on the next, and picking Yours there wrote the first one's plates into it. Share codes and backups left a kind's values out.
- After: each profile has its own. A code and a backup carry a kind's values (checked on the way in), not Yours.

## Who relies on the old behavior
- Players: both are new in this release, so none.
- Other features: Load gives a profile without them an empty table: PlateTypes.lua and StylePages.lua ask next(); the theme page asked only for a table, so an empty Yours would have been offered and cleared the layouts (YoursKept).
- Tests that encode it: platepage.lua and platetypes.lua: unchanged.

## States (the matrix)
What's set on profile A, then where you are: on B, back on A, on A's backup, on A's share code.
Test: Tools/offline/plateownprofilematrix.lua forever
Test: Tools/offline/plateownprofilematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-own-profile | what=a kind's height on=B | 1.5 | none |
| plate-own-profile | what=yours on=B | 2 | none |
| plate-own-profile | what=yours on=A's backup | 2 | none |
| plate-own-profile | what=yours on=A's code | 2 | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: two more lists copied on a profile switch. The plates' layouts are still one for all profiles, as before. Not seen in game.
