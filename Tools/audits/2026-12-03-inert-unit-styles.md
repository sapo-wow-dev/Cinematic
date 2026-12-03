# Unit, raid and personal resource styles: on at the game's look costs what off does (fix card)
Fix: with Style on and every unit, raid and personal resource look at the game's (a fresh install), these pages still hooked the game's bars, listened to target, roster and CVar events, re-dressed frames (about 5 a second with a target of target) and wrote the game's own look back on its frames; Mana text and the parked breath bars listened with nothing to show.
Found by: audit 2026-12-03 (Tools/inert-plan.md; Tools/sim/inert.py: Unit frame dress 11 KB/s, UnitStyle.lua:2641 timer 6 KB/s)
Code: Style/UnitStyle.lua: inert (Live, its kept flags), DressFrame, its bar hooks, later.GameSet, SoftenForecast, ns.RefreshUnitStyle, the watcher (inert.Watch), the portrait hook (inert.HookPortrait); Style/UnitAuraLift.lua: the UpdateAuras hook; Style/RaidStyle.lua: Live, Dress, DressName, TintOf, the member health hook, ns.RefreshRaidStyle, HookGame, Watch; Style/PersonalStyle.lua: Live, LiveLook, Apply and its three hooks; Style/PersonalMana.lua: Hear; Style/PersonalManaCost.lua: Sync, Start's and SetPaid's traces; Style/MirrorTimerStyle.lua: ns.ApplyMirrorTimers, its events
Clients: both
Base: fbb4edbe0b70c903e1a23940470af634c32b0ea7

## Before / after
- Before: Style on at the game's look (a fresh install's), the unit frames page dressed every frame on each target, focus, pet and roster change and on every CVar write, hooked 11 setters of the player, target and other frames' bars, re-dressed a frame 0.2 s after each of the game's color sets (the target of target's, every frame), and capped the bar numbers' size to the bar's height (the player saw smaller health and mana numbers than the game's own: 12 to 6 on an 8 tall bar offline). The raid page hooked five of the game's compact frame functions (run for nameplates too) and every member's health changes, and dressed every member on each update. The personal resource page hooked its bars' color and fill sets, and dressed on your power or spec changing. Mana text listened to 9 cast and mana events with Mana text off; our mana bar's mana ticks with the bar unticked; the breath bars wrote the game's own look back on each breath bar.
- After: at the game's look each page is as off: no hooks set, only its login and loading screen events, no dress, no writes; the bar numbers keep the game's size (on a frame whose own look and the theme are the game's, also while another frame's look isn't). One look changed: as before. Back to the game's look: put back once (as page off), then the hooks are out on their first line and the events unheard.

## Who relies on the old behavior
(`python -I Tools/audit.py refs later.styled RefreshUnitStyle RefreshRaidStyle UnitAuraLift ApplyMirrorTimers UpdateManaCost`, read every hit.)
- Players: anyone on the game's look saw the bar numbers capped to the bar's height; they now see the game's own size. A theme or any one look changed: unchanged.
- Other features: Camera/ShoulderCam.lua's stand-in target frame (dressed as TARGET: at the game's look no longer dressed, its numbers the game's size); Style/InterfaceRecolor.lua (calls ns.RefreshRaidStyle: its raid tint still goes on through Live's recolor part); GeneralStyle's RefreshAll; the Studio bands' refresh (Live asks each time while the Studio is open); UI/PersonalResources.lua (Mana text tick and switches call ns.UpdateManaCost, which now syncs the events).
- Other addons: none (no Support/ hits).
- Tests that encode it: Tools/offline/stylehooksmatrix.lua (unit-style-watch page=on: "dressed"), Tools/offline/stylehooksrestmatrix.lua (auras page=on: "work=3", with no plate), Tools/offline/raidhooksmatrix.lua (hooks set at load; general=on raid=on: "restyled=3" at the game's look); Dev/PreviewMatchUnits.lua (compares the preview with the real frames: their numbers' size at the game's look).

## States (the matrix)
part (unit, raid, prd, manacost, mirror; retail's mana bar: its own matrix, inert-mana-bar) x page (off, game, changed: the bars' texture Flat or the tick on, back: changed then the game's, settled) x client. Each cell: hooks set, events heard, our work on the game's step (a new target, its color/fill/value sets, a member's update, a cast), and the health bar's fill and (unit) numbers' size.
Test: Tools/offline/inertunitstylematrix.lua forever
Test: Tools/offline/inertunitstylematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| inert-unit-styles | part=unit page=off | hooks=1 events=11 work=0 look=game/game | hooks=0 events=2 work=0 look=game/game |
| inert-unit-styles | part=unit page=game | hooks=11 events=11 work=18 look=game/fitted | hooks=0 events=2 work=0 look=game/game |
| inert-unit-styles | part=unit page=back | hooks=11 events=11 work=18 look=game/fitted | hooks=11 events=2 work=0 look=game/game |
| inert-unit-styles | part=raid page=off | hooks=5 events=3 work=0 look=game | hooks=0 events=1 work=0 look=game |
| inert-unit-styles | part=raid page=game | hooks=6 events=3 work=5 look=game | hooks=0 events=1 work=0 look=game |
| inert-unit-styles | part=raid page=back | hooks=6 events=3 work=5 look=game | hooks=6 events=1 work=0 look=game |
| inert-unit-styles | part=prd page=off | hooks=0 events=3 work=0 look=game | hooks=0 events=1 work=0 look=game |
| inert-unit-styles | part=prd page=game | hooks=3 events=3 work=0 look=game | hooks=0 events=1 work=0 look=game |
| inert-unit-styles | part=prd page=back | hooks=3 events=3 work=0 look=game | hooks=3 events=1 work=0 look=game |
| inert-unit-styles | part=manacost page=off | hooks=0 events=9 work=0 look=- | hooks=0 events=1 work=0 look=- |
| inert-unit-styles | part=manacost page=game | hooks=0 events=9 work=0 look=- | hooks=0 events=1 work=0 look=- |
| inert-unit-styles | part=manacost page=back | hooks=0 events=9 work=0 look=- | hooks=0 events=1 work=0 look=- |
| inert-mana-bar | page=off | hooks=0 events=7 work=0 look=- | hooks=0 events=5 work=0 look=- |
| inert-mana-bar | page=game | hooks=0 events=7 work=0 look=- | hooks=0 events=5 work=0 look=- |
| inert-mana-bar | page=back | hooks=0 events=7 work=0 look=- | hooks=0 events=5 work=0 look=- |
| inert-unit-styles | part=mirror | hooks=0 events=2 work=1 look=- | hooks=0 events=0 work=0 look=- |

## Expectations changed
Existing checks whose expectation this fix changes (`audit.py oldtests`, the guard). Each needs the user's OK before the commit.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/stylehooksmatrix.lua | unit-style-watch page=on (Style on, every look the game's) | dressed | none | the user, 2026-12-03 |
| Tools/offline/stylehooksrestmatrix.lua | style-hooks-rest what=auras page=on (no plate up) | work=3 | work=0 | the user, 2026-12-03 |
| Tools/offline/raidhooksmatrix.lua | raid-style-hooks: every cell (its stand-in reads the hooks set at load) | restyled=0/1/3 | no hook (set only once a raid look isn't the game's or Recolor has a theme's ring; the test's states are all the game's look, theme "game") | the user, 2026-12-03 |
| Tools/offline/manacosttrace.lua | trace on: the cast and its 5 ticks logged | 5+ lines | unchanged: the test turns Mana text on now (the user's pick: off by default, its events aren't heard, so the test's setup, not its pin) | the user, 2026-12-03 |

## Risk
medium: who could notice: players on the game's look see the unit frames' bar numbers at the game's size instead of capped to the bar (wanted: the game's look is the game's). A setting changed from a profile load, a theme pick or the settings window: Live is asked again on each (ns.BumpSettings, SETTINGS_CHANGED; each page's own rows ask LiveAgain). Not proven offline (in-game only): a page's look switched by Addon Conflicts' yield (ns.StyleSwitchYielded) while the settings stay the same (Live kept till the next bump); the stand-in self target (Shoulder Cam) at the game's look; the bar records dropped at rest (UnitStyle's Forget) and read again from the bars on the next dress (a druid's form changed while resting); retail's mana bar's "used lately" fade when the bar is ticked on mid-session (its mana is heard from the tick on).
