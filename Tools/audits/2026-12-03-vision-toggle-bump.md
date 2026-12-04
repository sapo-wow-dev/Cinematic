# Visions: a vision turned on by key, wheel or welcome window works at once (fix card)
Fix: ns.ToggleVision wrote the vision's switch without a settings bump, so every kept answer reading it (Card Vision's rare, streak, quest line and near watches; Emote Vision's plates, mouse and buffs) kept its old answer till the settings window closed or a profile loaded
Found by: release review 2026-12-03 (v2.1.40)
Code: QoL/MarkerWheel.lua: ToggleVision
Clients: both
Base: 34a35bfd

## Before / after
- Before: Card Vision or Emote Vision turned on with its Toggle key, the Vision wheel or the welcome window's Visions page: Rare spotted, Rare felled, Kill streak, the boss Near look, Quest progress / Discovered lines, and Emote Vision's Guild, Ally, Eyes, Stalked and Buff cards stayed silent till the settings window was opened and closed or a profile switched. Turned off the same way, their watchers kept running.
- After: turned on or off by any of them, as from the settings: at once.

## Who relies on the old behavior
- Players: nobody wants the stale answer; the settings path already bumped.
- Other features: ns.ToggleVision callers: the Vision wheel, Cinematic_ToggleVision keybinds, Welcome.lua's Visions page. A bump also wakes the frames' pass (ns.framesWake) and asks every SettingsGate again: once per toggle.
- Other addons: none.
- Tests that encode it: inertvisionsmatrix (inert-visions unchanged).

## States (the matrix)
The vision (Card Vision with Rare spotted / Emote Vision with Someone buffs you), how it was turned (settings / key), on or off.
Test: Tools/offline/inertvisionsmatrix.lua forever
Test: Tools/offline/inertvisionsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| vision-toggle | by=key to=on | listening=no | listening=yes |
| vision-toggle | by=key to=off | listening=yes | listening=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one settings bump per key press (each SettingsGate asked again on its next read, the frames' pass once). Not proven offline: the welcome window's page (it calls the same function).
