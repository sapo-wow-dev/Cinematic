# Nameplates: cast bars, health bars and aura icons cost nothing at the game's look (fix card)
Fix: with Style on and every nameplate look at the game's (a fresh install's defaults), every plate's cast bar still got 5 hooks and a per-frame OnUpdate, a full restyle on each cast event, a garbage table per color the game set, 5 events heard; the health style heard plates added and woken, loading screens and fights' ends; every plate's aura list refresh was hooked, with Style off too
Found by: audit 2026-12-03 (Tools/inert-plan.md, Style items 1 and 8)
Code: Style/PlateCastStyle.lua: Changes/Live, Restyle, Hook, Apply, StylePlate, StyleGame, ns.RefreshPlateCastStyle, the watcher; Style/PlateHealthStyle.lua: Live, Rewatch, ns.RefreshPlateHealthStyle, the watcher, OnWake; Plates/PlateLayout.lua: HookAuras, ns.PlateHookAuras, ns.RefreshPlateAuraLooks
Clients: both
Base: 068ba056af8b8f4dca1797e8f756be7f456ec052

## Before / after
- Before: nothing seen differed, but at the game's look each plate's cast bar was hooked as it came and restyled to the game's look on every cast event and every frame's check; plates added ran the health style's 5-8 reads; every aura refresh on every plate ran the aura hook; the cast style heard plates added, loading screens, addons loading, boss and arena events; the health style plates added, loading screens and every fight's end.
- After: at the game's look (or Style off) none of it: no hook on any plate's cast bar, health bar or aura list, no run, no write, none of those events, Layout's own three (plates added, plate CVars, loading screens) too: heard only while a layout moves something or the aura look is wanted (asked again by ns.PlateLayoutChanged, the aura refresh and settings bumps; a plate style or size changed while unheard is caught as the previews next read the recipe or extents, ns.plateLayoutWatch.Fresh). A look changed: as before for that part only (the cast bar: only plates added heard, the frames' events only for the kinds changed). Changed then back: the bar is put back at the game's look once; its hooks (they can't be taken off) return at their first line; the events are let go.
- The cast bar's color hook fills one kept table per bar instead of a new one per color; FILLS.game is a plain false (no texture lookup per read).

## Who relies on the old behavior
(`python -I Tools/audit.py refs RefreshPlateCastStyle RefreshPlateHealthStyle RefreshPlateAuraLooks PlateHookAuras`, every hit read.)
- Players: none see a change at the game's look. A changed look turned back to the game's: put back once by the page's refresh (or a profile/theme/settings-close bump, ns.Listen SETTINGS_CHANGED); before, put back by the next cast event.
- Other features: the previews (ns.StylePlateCast, PlateCopy.lua) ask the same Live, asked each call while the settings or Studio are open. General's refresh list, Nameplate Quick's refresh, Studio's cast editor call the refreshes, which ask again first. Row Looks (PlateRowLook.lua) still reach bars through ns.SetPlateBarOverride.
- Other addons: none (no Support/ hit).
- Tests that encode it: castplateasmatrix (sets db by hand, then refreshes: asks again), gameplate.lua, platefullmatrix (finds Full through the refresh's upvalues: still there), platekindfadematrix, platelayout*.lua (load PlateLayout.lua alone: guarded, no ns.SettingsGate there), Dev/PlateMatchTest, PreviewMatch, StyleSixTest (refresh after their settings).

## States (the matrix)
Style (off / inert: on, every look the game's / changed: one look / back: changed, a plate styled, then back), which look (the nameplates' cast fill Flat / plate theme Clean / Debuff numbers off / a Layout, All plates balanced), what happens (a plate added / a cast on a plate up, then its debuffs refreshed), the client. Cell: hooks on cast/health/aura frames, runs of each part's work, our writes, events our three files hear, and what's seen (cast fill, health fill, debuff numbers).
Test: Tools/offline/inertplatestylematrix.lua forever
Test: Tools/offline/inertplatestylematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| inert-plate-styles-forever | style=off | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=inert | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=cast event=added | * | hooks=5/0/0 runs=1/0/0 writes=2 events=1/0/0 ; cast=ours health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=cast event=cast | * | hooks=5/0/0 runs=2/0/0 writes=5 events=1/0/0 ; cast=ours health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=health event=added | * | hooks=0/1/0 runs=0/2/0 writes=1 events=0/1/0 ; cast=game health=ours numbers=shown |
| inert-plate-styles-forever | style=changed look=health event=cast | * | hooks=0/1/0 runs=0/0/0 writes=0 events=0/1/0 ; cast=game health=ours numbers=shown |
| inert-plate-styles-forever | style=changed look=auras | * | hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/3 ; cast=game health=game numbers=hidden |
| inert-plate-styles-forever | style=back look=cast | * | hooks=5/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=back look=health | * | hooks=0/1/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=back look=auras | * | hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=layout event=added | * | hooks=3/0/1 runs=0/0/5 writes=0 events=0/0/3 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=changed look=layout event=cast | * | hooks=3/0/1 runs=0/0/0 writes=0 events=0/0/3 ; cast=game health=game numbers=shown |
| inert-plate-styles-forever | style=back look=layout | * | hooks=3/0/1 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=off | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=inert | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=changed look=cast event=added | * | hooks=5/0/0 runs=1/0/0 writes=2 events=1/0/0 ; cast=ours health=game numbers=shown |
| inert-plate-styles-retail | style=changed look=cast event=cast | * | hooks=5/0/0 runs=2/0/0 writes=5 events=1/0/0 ; cast=ours health=game numbers=shown |
| inert-plate-styles-retail | style=changed look=health event=added | * | hooks=0/1/0 runs=0/2/0 writes=1 events=0/1/0 ; cast=game health=ours numbers=shown |
| inert-plate-styles-retail | style=changed look=health event=cast | * | hooks=0/1/0 runs=0/0/0 writes=0 events=0/1/0 ; cast=game health=ours numbers=shown |
| inert-plate-styles-retail | style=changed look=auras | * | hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/3 ; cast=game health=game numbers=hidden |
| inert-plate-styles-retail | style=back look=cast | * | hooks=5/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=back look=health | * | hooks=0/1/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=back look=auras | * | hooks=0/0/1 runs=0/0/2 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=changed look=layout | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |
| inert-plate-styles-retail | style=back look=layout | * | hooks=0/0/0 runs=0/0/0 writes=0 events=0/0/0 ; cast=game health=game numbers=shown |

(Every cell changes in cost only: the "seen" half is the same before and after in all 32. Layout's cells: a layout (balanced) is WoW Forever's alone; on retail it does nothing, as before.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: plates and cast bars are on screen all the time. Pinned offline: the 32 cells both clients, castplateas/follow/profile, platethemegate, platekindfade, platefull, gameplate, castframe, castlook, auraplate, platelayout* unchanged. Not proven offline (in game): a cast bar mid-cast when its look goes back to the game's (put back by the refresh with the fill kept at Apply; its color is the game's last while ours was on, the game's next set fixes it); a plate kept by the game while asleep or pooled and restyled by its own hooks; the boss and arena bars' events registered only with their look changed; the health style's nameplate Style CVar hold now heard on loading screens and fights' ends only while held; Layout's three events now come on at PLAYER_LOGIN (once) or a change, so a loading screen's `active = nil` no longer runs while unheard (a layout's data changed without ns.PlateLayoutChanged or a bump would wait for one).
