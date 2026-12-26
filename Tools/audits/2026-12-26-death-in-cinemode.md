# Death Vision's dark with the death camera off, for a new player (fix card)
Fix: a new install holds Death Vision to CineMode, and with the death camera off CineMode ends as you die: the dark never came
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: Core.lua: IsBusy, ShouldBeCinematic (ns.cineOffCorpse); Atmosphere/DeathVision.lua: DarkOn
Clients: both
Base: 07e02ca0c2da26649fbc918ca2263c9b2f995a21

## Before / after
- Before: no dark while you lie dead, unless Death Vision's row outside CineMode was ticked.
- After: CineMode off only because you lie dead counts as on for the dark; anything else keeping it off doesn't.

## Who relies on the old behavior
- Players: none; with the row ticked (everyone from before) nothing changes.
- Other features: CineMode itself goes off as before.
- Tests that encode it: deathpagematrix, deathoutsidematrix: unchanged.

## States (the matrix)
The row outside CineMode, CineMode, the death camera, alive/dead/released, something else keeping CineMode off.
Test: Tools/offline/deathincinematrix.lua forever
Test: Tools/offline/deathincinematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| death-in-cine-forever | row=cinemode cine=on camera=off cursor=free | cine=off dark=no | cine=off dark=yes |
| death-in-cine-retail | row=cinemode cine=on camera=off cursor=free | cine=off dark=no | cine=off dark=yes |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: new installs with the death camera off. The dark itself on screen isn't proven offline.
