# Reset: the Style pages' nameplate settings given back at once (fix card)
Fix: Reset Settings or Reset Everything, then a reload in a fight, left the nameplate settings picked on the Style pages (cast bar, aggro, aura, info, stacking and simplified ticks; Plate size and the like, and the nameplate Style, after a settings change) at ours for good
Found by: audit 2026-12-31 (the user: do the Cast Bar Information settings go back on reset)
Code: Profiles/Profiles.lua: ns.ResetAddon; Style/PlateHealthStyle.lua: HoldPlateStyle, Wanted (ns.ApplyStyleHolds)
Clients: both
Base: 7808da10

## Before / after
- Before: a reset put back the settings kept in savedCVars, not the ticks (yours in savedCVarBits): those came back only at the reload's logout. Where the reload waits ("Type /reload to finish": Forever, the reset confirmed with Enter or the gamepad) and a fight started first, the logout couldn't write them, and the reset had wiped the note of yours. The numbers and the nameplate Style came back at the reset, but any settings change before the reload held them again, with the same end.
- After: a reset gives all of them back at once, and none is held again before the reload.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ReleaseStyleHolds savedCVarBits ResetAddon`)
- Players: none. The picks themselves aren't touched: Reset Settings still keeps them in your own profiles (pinned: pick=kept), and they're held again at the login after.
- Other features: ns.ReleaseStyleHolds is what /cine stop and the logout already call; the logout after a reset finds nothing left to give back. ns.resetUnderWay is read by the two holds only, and goes with the reload.
- Other addons: none (Support/: 0).
- Tests that encode it: none. cvarresetmatrix covers savedCVars alone; Dev/ResetCvarsTest.lua and Dev/WelcomeWinTest.lua reset and then reload.

## States (the matrix)
Reset Settings or Everything; the setting (nameplate Style, Plate size, a cast bar tick); not held, held, or left over from a logout in a fight; a built-in profile or your own; a settings change before the reload or none; read in the same frame, after a calm reload's logout, after one in a fight.
Test: Tools/offline/plateresetmatrix.lua forever
Test: Tools/offline/plateresetmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-holds-reset | setting=style held=yes change=yes read=sameframe | * | * |
| plate-holds-reset | setting=style held=yes change=yes read=fightlogout | * | * |
| plate-holds-reset | setting=size held=yes change=yes read=sameframe | * | * |
| plate-holds-reset | setting=size held=yes change=yes read=fightlogout | * | * |
| plate-holds-reset | setting=tick held=yes read=sameframe | * | * |
| plate-holds-reset | setting=tick held=yes read=fightlogout | * | * |
| plate-holds-reset | setting=tick held=left change=no read=sameframe | ours pick=game | yours pick=game |
| plate-holds-reset | setting=tick held=left change=no read=fightlogout | ours pick=game | yours pick=game |

(The * rows: "ours" to "yours", the pick part the same; the pins say each cell's own.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a reset, between it and its reload. Cost: a reset's click; else one table read more per pick when the holds are worked out (a settings change, login, a fight's end, a loading screen), no garbage. Not proven offline: the real reload (stubbed). Not covered: ticks left over from a logout in a fight with the Style module then turned off (its file isn't loaded, so nothing gives them back, reset or not).
