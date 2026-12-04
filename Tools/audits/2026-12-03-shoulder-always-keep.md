# Shoulder Cam: a ticked Always keeps it everywhere for existing players (fix card)
Fix: since 97b2356e a row's rule replaces its Always tick; every account has a default rule saved on the Shoulder Cam row, so players who ticked Always would have seen it pause indoors (and on mounts, under the older defaults) with nothing changed
Found by: release review 2026-12-03 (v2.1.40); the user picked "keep old for them" (2026-12-03)
Code: Migrations.lua: ns.ShoulderAlwaysKeep and its step
Clients: both
Base: 72c7d910

## Before / after
- Before (this release without the update): Always ticked on the Shoulder Cam row, rule still a default: the rule decided, the Shoulder Cam paused indoors (and on mounts under the older defaults).
- After: once, at the update, that rule is cleared (""), so the ticked Always counts and the Shoulder Cam stays on everywhere, as in v2.1.39. A rule of the player's own stays (and replaces Always, as on every row). Not ticked: nothing changes.

## Who relies on the old behavior
- Players: Always ticked with a default rule (they relied on Always meaning everywhere). Every profile and reset point updated too.
- Other features: ns.AlwaysTickOn (ShoulderCam.lua's pause, ns.ShoulderPausedMounted), Core.lua's default fill (a cleared "" stays cleared).
- Other addons: none.
- Tests that encode it: the upgrade check (CHANGED frameRules shoulder:cam on the flipped player: meant).

## States (the matrix)
Always ticked or not; the saved rule (each of the three defaults, the player's own, cleared).
Test: Tools/offline/shoulderalwaysmatrix.lua forever
Test: Tools/offline/shoulderalwaysmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| shoulder-always | always=on rule=old | always=no rule=old | always=counts rule=cleared |
| shoulder-always | always=on rule=mid | always=no rule=mid | always=counts rule=cleared |
| shoulder-always | always=on rule=new | always=no rule=new | always=counts rule=cleared |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: once per account at login, only Always ticked with a default rule. A player who ticked Always and wanted the default rule's pauses would have to tick Always off (Always meant everywhere until 97b2356e).
