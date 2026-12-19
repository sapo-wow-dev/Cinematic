# Tint pages: the Time of day switch is the tint's master, and the pages say so (fix card)
Fix: with the Time of day switch (tintPage) off, the game draws no tint at all (Core.lua effectAsk wants the tint only while it is not false: the zone moods and the Color tint go with it), but the Zones, Time of day and Color tint pages kept showing the zone look and the Color tint, and their tooltip said only the time colors go.
Found by: audit 2026-12-18 (after the user's "Right now" report on the Zones page)
Code: Style/TintStyle.lua: Shown, UpdatePreview, RefreshRecipe, RefreshAll (Color tint page's line), the Time of day switch tooltip
Clients: both
Base: HEAD

## Before / after
- Before: Time of day off, Zones or Color tint on: the "Right now" line said Zone (or the Zones look), the Zone mood and Color tint pills showed and the preview drew them. In the game nothing was drawn.
- After: Time of day off: "Right now: None", no pills, the preview drawn plain. The Time of day tooltip says it turns the whole tint off. Nothing drawn in the game changes.

## Who relies on the old behavior
(`python -I Tools/audit.py refs tintPage`, every hit read.)
- Players: nothing saved, nothing written. Built-in profiles Auto-Hide UI and Blank Slate, the Welcome window's Tint switch and Show Me's tint set tintPage false to turn the tint off: they keep doing it, as the game gate (Core.lua) is untouched.
- Other features: Tint.lua's draw path (FilterPreset, HerePreset, Live) is left alone: tests and the Atmosphere previews call UpdateTint directly with the page off (atmopreview.lua, inertatmospherematrix.lua) and need it to draw.
- Other addons: none (Support/ 0 hits).
- Tests that encode it: tintpages.lua's 8-state strip (the Time off rows; see below), tintswitchesmatrix.lua (new).

## States (the matrix)
The Zones, Time of day and Color tint switches (8 cells), what the Time of day strip says and whether the game draws.
Test: Tools/offline/tintswitchesmatrix.lua forever
Test: Tools/offline/tintswitchesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tint-switches | zones=on time=off color=on | look=Zone zonepill=y colorpill=y tint=off | look=None zonepill=n colorpill=n tint=off |
| tint-switches | zones=on time=off color=off | look=Zone zonepill=y colorpill=n tint=off | look=None zonepill=n colorpill=n tint=off |
| tint-switches | zones=off time=off color=on | look=None zonepill=n colorpill=y tint=off | look=None zonepill=n colorpill=n tint=off |

## Expectations changed
The user chose "Master: off = no tint at all" on 2026-12-18 (the choice read: "The pages, preview and tooltips change to say it: Time of day off means no tint, the Zones and Color tint parts show as off with it. 4 of the 8 switch states then show an empty preview.").
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/tintpages.lua | Strip (time off): Right now, the Zone mood pill, the Color tint pill, "what you see" | Time off kept the zone look and the Color tint on the strip | None, no pills | 2026-12-18 ("Master") |

## Risk
low: the strip, preview and a tooltip only; no game draw, saved key or built-in profile changes. Not proven offline: Core.lua's effectAsk gate is mirrored in the matrix (tint=), not run; in game, the Zones page with Time of day off.
