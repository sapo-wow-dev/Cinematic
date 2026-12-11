# Nameplate Style's game settings: nothing heard while none is picked (fix card)
Fix: c5331d43's holds frame heard PLAYER_LOGIN and every loading screen for good, with every game setting at The game's and with Style off; the inert rule (on but unchanged costs what off costs) broke for every player
Found by: checkup 2026-12-11 (inertplatestylematrix: every cell events=0/2/x where 0/0/x is pinned)
Code: Style/PlateHealthStyle.lua: the game settings' Rewatch, ns.ApplyStyleHolds, the holds frame's events; Core.lua: PLAYER_LOGIN (calls ns.ApplyStyleHolds)
Clients: both
Base: 5b9ac46e

## Before / after
- Before: the frame behind the Style pages' game settings (Plate size, aura display, cast highlights, aggro, info, stacking, simplified plates) kept PLAYER_LOGIN after login and PLAYER_ENTERING_WORLD always, so every loading screen ran ns.ApplyStyleHolds (11 settings, ~30 ticks read by Wanted, a GetCVar per tick setting through Has, C_CVar.GetCVarBitfield per held tick) even with every one at The game's and with Style off. Nothing seen differed.
- After: the login heard through Core.lua's own PLAYER_LOGIN (it already gives these back at PLAYER_LOGOUT), the holds frame registering nothing at load; it runs at the end of Core's login steps, where the frame's own handler ran just after them before. Loading screens heard only while one of these settings is picked (not The game's, whatever its page or Style say), a tick or number is held, or a hold or let-go waits for a fight's end. All at The game's (a fresh install): nothing heard but a settings change, as before for CVAR_UPDATE and PLAYER_REGEN_ENABLED.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ApplyStyleHolds ReleaseStyleHolds PLAYER_ENTERING_WORLD`, every hit read.)
- Players: none see a change. A pick still holds again at every loading screen (picked = heard). A pick turned to The game's: let go by that settings change itself (SETTINGS_CHANGED runs ApplyStyleHolds), the loading screens no longer needed.
- Other features: /cine resume (Core.lua's resume list) and the pages (Options.lua, PlateQuickPage.lua, Studio Recipes) call ns.ApplyStyleHolds directly: unchanged, and each recomputes what's heard. /cine stop and logout (ns.ReleaseStyleHolds): unchanged; a pick stays heard (ApplyStyleHolds returns nothing wanted while stopped, as before). A tick left over from a logout in a fight is put back at login (Core's PLAYER_LOGIN) or waits as pending (heard). plategameholds step 5b fires PLAYER_LOGIN a second time in one load: Core's frame keeps it registered, so the hold is still taken again.
- Other addons: none.
- Tests that encode it: inertplatestylematrix (its pins: the old 0/0/0 comes back); plategameholds, platestyleyours/logout/list, plateholdsfight, platesettingsonly, platereleasefight call ApplyStyleHolds or fire events with a pick made: kept (run below). Dev/StyleStudioTest.lua plategameholds: a pick made before each step.

## States (the matrix)
Style (off / inert / changed / back), which look (cast / health / auras / layout), what happens (plate added / a cast), the client. Cell: hooks, runs, writes, events our three plate files hear, what's seen. The holds' own states (picked, held, pending, in a fight, stopped, logout) are in plategameholds, plateholdsfightmatrix, platereleasefightmatrix, platestylelogoutmatrix: kept unchanged.
Test: Tools/offline/inertplatestylematrix.lua forever
Test: Tools/offline/inertplatestylematrix.lua retail
Test: Tools/offline/plateholdsfightmatrix.lua forever
Test: Tools/offline/plateholdsfightmatrix.lua retail
Test: Tools/offline/platereleasefightmatrix.lua forever
Test: Tools/offline/platereleasefightmatrix.lua retail
Test: Tools/offline/platesettingsonlymatrix.lua forever
Test: Tools/offline/platesettingsonlymatrix.lua retail
Test: Tools/offline/platestyleyoursmatrix.lua forever
Test: Tools/offline/platestyleyoursmatrix.lua retail
Test: Tools/offline/platestylelogoutmatrix.lua forever
Test: Tools/offline/platestylelogoutmatrix.lua retail
Test: Tools/offline/platestylelistmatrix.lua forever
Test: Tools/offline/platestylelistmatrix.lua retail

## Meant to change
The PlateHealthStyle count (events' middle number) drops by 2 in every cell, both clients: the pins as they were before c5331d43.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| inert-plate-styles-forever | style=off | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=inert | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=cast event=added | * | hooks=5/0/0 runs=1/0/0 writes=2 events=1/0/0 ; cast=ours health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=cast event=cast | * | hooks=5/0/0 runs=1/0/0 writes=5 events=1/0/0 ; cast=ours health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=health event=added | * | hooks=0/1/0 runs=0/2/0 writes=1 events=0/1/0 ; cast=game health=ours numbers=shown |
| inert-plate-styles-forever | style=changed look=health event=cast | * | hooks=0/1/0 runs=0/0/0 writes=0 events=0/1/0 ; cast=game health=ours numbers=shown |
| inert-plate-styles-forever | style=changed look=auras | * | hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/3 ; cast=game health=game numbers=hidden |
| inert-plate-styles-forever | style=changed look=layout event=added | * | hooks=3/0/1 runs=0/0/5 writes=0 events=0/0/3 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=layout event=cast | * | hooks=3/0/1 runs=0/0/0 writes=0 events=0/0/3 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=back look=cast | * | hooks=5/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=back look=health | * | hooks=0/1/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=back look=auras | * | hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=back look=layout | * | hooks=3/0/1 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=off | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=inert | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=changed look=cast event=added | * | hooks=5/0/0 runs=1/0/0 writes=2 events=1/0/0 ; cast=ours health=game numbers=shown |
| inert-plate-styles-retail | style=changed look=cast event=cast | * | hooks=5/0/0 runs=1/0/0 writes=5 events=1/0/0 ; cast=ours health=game numbers=shown |
| inert-plate-styles-retail | style=changed look=health event=added | * | hooks=0/1/0 runs=0/2/0 writes=1 events=0/1/0 ; cast=game health=ours numbers=shown |
| inert-plate-styles-retail | style=changed look=health event=cast | * | hooks=0/1/0 runs=0/0/0 writes=0 events=0/1/0 ; cast=game health=ours numbers=shown |
| inert-plate-styles-retail | style=changed look=auras | * | hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/3 ; cast=game health=game numbers=hidden |
| inert-plate-styles-retail | style=changed look=layout | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=back look=cast | * | hooks=5/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=back look=health | * | hooks=0/1/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=back look=auras | * | hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=back look=layout | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: nothing seen changes; what's heard shrinks only where nothing is picked, held or waiting. Cost: one loop over the 11 settings (~30 keys, two table reads each) folded into ApplyStyleHolds' own (a settings change, login, a fight's end, a picked player's loading screens), plus an 11-entry loop in Rewatch when nothing else says heard; no garbage. Saves ApplyStyleHolds (~30 Wanted reads, a pcall'd GetCVar per tick setting) on every loading screen for every player with nothing picked. Not proven offline: a real login's order (PLAYER_LOGIN, then PLAYER_ENTERING_WORLD registered inside it and heard the same login), as plategameholds' in-game run (Dev/StyleStudioTest.lua) still shows with a pick.
