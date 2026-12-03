# Atmosphere and its Visions: on but unchanged costs nothing (fix card)
Fix: pages on with nothing in them that draws (and pages off) still read the zone, weather, your body's whereabouts, your health and mana, every cast and the music's row several times a second
Found by: audit 2026-12-03 (Tools/inert-plan.md, Tools/sim/inert.py)
Code: Atmosphere/Tint.lua: UpdateTint, WeatherTargetColor, ns.tintPace.draws/Live; Atmosphere/DeathVision.lua: ns.UpdateDeathVision; Atmosphere/LowHealth.lua: events OnEvent, ns.vitalsGate, ns.RefreshLowHealth; Atmosphere/ManaVision.lua: its FeatureLoop's wanted, gate, ns.RefreshManaVision; Atmosphere/TeleportVision.lua: its FeatureLoop's wanted, barWatcher; Atmosphere/Music.lua: ns.UpdateMusic (the pace), ns.musicPace.Still/Plain
Clients: both
Base: fbb4edbe

## Before / after
- Before: with the tint at strength 0 or None (or the vignette, weather, inn glow at 0) the tint's whole pass ran 5 times a second (zone names, the weather, a table a second); Death Vision's screen read your body's whereabouts with its page off; Vitals' health, hit and fight events stayed registered with the page off or Screen edges unticked; Low mana's loop ran 4 times a second with an empty Show in row and its power events always came in; Teleport Vision ran every frame with its page on and no cast, and made a timer closure per cast with its page off; the music's full pass ran 5 times a second with the Audio page off (a volume read) or on with its row on everywhere (the row's facts).
- After: none of that runs until something in the page draws or acts. What shows is the same: a layer at 0 drew nothing before either.

## Who relies on the old behavior
- Players: none see a change. Two small timing differences: raising a tint/vignette/weather strength from 0 now fades in over the Fade in time instead of jumping in (the level was held at full with nothing drawn); Death Vision turned on while already a ghost goes by the map's corpse marker, not the spot kept while its page was off.
- Other features: the Death card's banner (Cards) still checks every pass (unchanged). Teleport Vision's portal now wakes from the cast's events (next frame) and the once-a-second loop sync.
- Settings set by `/run CinematicDB.x = y` alone (no settings window, profile, theme or test kit): the kept answers (ns.SettingsGate) don't see them till the next of those or a loading screen (Vitals, Low mana events; Low mana loop; tint layers; music's plain check).
- Tests that encode it: vitalswakematrix, vitalssettlematrix, vitalsdraw, vitalsflash, manavision, manavisionloopmatrix, teleportcastmatrix, musichooksmatrix, musicvolume, atmopreview, death*matrix: see Expectations.

## States (the matrix)
Part (tint, vignette, weather, inn, map, death, vitals, mana, teleport, music) x state (off, nothing, picked) x CineMode (on, off), both clients. Cells: cost (reads, garbage, events, loop, timer, closures, row) and what's seen (tint textures drawn, map dim, death screen, edges, veil, portal and cast bar, music on and volume). The part left out: Tools/sim/inert.py.
Test: Tools/offline/inertatmospherematrix.lua forever
Test: Tools/offline/inertatmospherematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| inert-atmosphere | part=tint state=nothing cine=on | cost=reads+garbage seen=drawn=0 | cost=none seen=drawn=0 |
| inert-atmosphere | part=vignette state=nothing cine=on | cost=reads+garbage seen=drawn=0 | cost=none seen=drawn=0 |
| inert-atmosphere | part=weather state=nothing cine=on | cost=reads+garbage seen=drawn=0 | cost=none seen=drawn=0 |
| inert-atmosphere | part=inn state=nothing cine=on | cost=reads+garbage seen=drawn=0 | cost=none seen=drawn=0 |
| inert-atmosphere | part=map state=nothing cine=on | cost=reads+garbage seen=drawn=0 | cost=none seen=drawn=0 |
| inert-atmosphere | part=death state=off cine=on | cost=reads seen=none | cost=none seen=none |
| inert-atmosphere | part=death state=off cine=off | cost=reads seen=none | cost=none seen=none |
| inert-atmosphere | part=vitals state=off cine=on | cost=events seen=none | cost=none seen=none |
| inert-atmosphere | part=vitals state=off cine=off | cost=events seen=none | cost=none seen=none |
| inert-atmosphere | part=vitals state=nothing cine=on | cost=events+woke seen=none | cost=none seen=none |
| inert-atmosphere | part=vitals state=nothing cine=off | cost=events seen=none | cost=none seen=none |
| inert-atmosphere | part=mana state=off cine=on | cost=events seen=none | cost=none seen=none |
| inert-atmosphere | part=mana state=off cine=off | cost=events seen=none | cost=none seen=none |
| inert-atmosphere | part=mana state=nothing cine=on | cost=events+loop seen=none | cost=none seen=none |
| inert-atmosphere | part=mana state=nothing cine=off | cost=events seen=none | cost=none seen=none |
| inert-atmosphere | part=teleport state=off cine=on | cost=timer+closures seen=portal=hidden bar=full | cost=none seen=portal=hidden bar=full |
| inert-atmosphere | part=teleport state=off cine=off | cost=timer+closures seen=portal=hidden bar=full | cost=none seen=portal=hidden bar=full |
| inert-atmosphere | part=teleport state=nothing cine=on | cost=timer+closures+loop seen=portal=hidden bar=full | cost=timer seen=portal=hidden bar=full |
| inert-atmosphere | part=teleport state=nothing cine=off | cost=timer+closures seen=portal=hidden bar=full | cost=none seen=portal=hidden bar=full |
| inert-atmosphere | part=teleport state=picked cine=on | cost=timer+closures+loop seen=portal=shown bar=faded | cost=timer seen=portal=shown bar=faded |
| inert-atmosphere | part=teleport state=picked cine=off | cost=timer+closures seen=portal=hidden bar=full | cost=none seen=portal=hidden bar=full |
| inert-atmosphere | part=music state=off cine=on | cost=reads seen=music=1 volume=0.55 | cost=none seen=music=1 volume=0.55 |
| inert-atmosphere | part=music state=off cine=off | cost=reads seen=music=1 volume=0.55 | cost=none seen=music=1 volume=0.55 |
| inert-atmosphere | part=music state=nothing cine=on | cost=row+reads seen=music=1 volume=0.55 | cost=reads seen=music=1 volume=0.55 |
| inert-atmosphere | part=music state=nothing cine=off | cost=row+reads seen=music=1 volume=0.55 | cost=reads seen=music=1 volume=0.55 |
| inert-atmosphere | part=tint state=picked cine=on | cost=reads+garbage seen=drawn=1 | cost=reads seen=drawn=1 |
| inert-atmosphere | part=map state=picked cine=on | cost=reads+garbage seen=drawn=0 map=dim | cost=reads seen=drawn=0 map=dim |

(The last two aren't this card's own change: the /perf garbage work in Atmosphere/Tint.lua
(a shared NO_TINT, scratch tables, GradeTint for the redraw's closure), uncommitted beside it,
took the garbage of a picked tint's redraw away. What's drawn is the same.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/inertatmospherematrix.lua | part=tint state=picked cine=on | cost=reads+garbage seen=drawn=1 | cost=reads seen=drawn=1 | the user, 2026-12-03 |
| Tools/offline/inertatmospherematrix.lua | part=map state=picked cine=on | cost=reads+garbage seen=drawn=0 map=dim | cost=reads seen=drawn=0 map=dim | the user, 2026-12-03 |

## Risk
low: costs only; what shows is pinned per cell. Not proven offline: the real game's event order on a cast (Camera.lua notes it, Teleport Vision wakes a frame later), PLAYER_ENTERING_WORLD syncing the health and power events at login, the settings window's close bump reaching every gate.
