# Tint: what an existing player's saved settings draw after today's Tint work (fix card, audit only: no code fix)
Fix: none. A check the user asked for: today's Tint commits (Night default 0.65 -> 0.40, every phase shown from 50%, the new Color tint and floor keys, new zone moods, the Zones and Time of day switches) must leave what an existing player's tint draws as it was, except the new moods ("we added some new tints ... other than that it should be the same").
Found by: audit 2026-12-18 (the user, "so tints are the same now as they were before?")
Code: Atmosphere/Tint.lua, Style/TintStyle.lua, Migrations.lua (NightKeepForOld, TintColorFromPreset)
Clients: both
Base: e28eb1d6

## Before / after
- Before: the tint at 67f229c8^ (this morning, before the Tint work), for a player with nothing saved, an own Night strength, or own Night and Day colours, in Dun Morogh (it always had a mood) and in Riverglades (no mood).
- After: Dun Morogh draws exactly the same at every hour tested (2, 5, 7, 10, 13, 17, 19, 22), with each kind of save, both clients. Riverglades now draws its new Swamp and jungle mood (12c8a96c), the "new tints".

## Who relies on the old behavior
- Players: existing players keep Night at 65% (Migrations.lua NightKeepForOld writes it into their live settings, saved profiles and reset points); their saved phase values still draw the same (86e462af only changed the number the sliders show: the shown value is the stored one over twice the phase default, so a saved 65% Night shows as 81%). New installs and resets start Night at 40% (a deliberate change).
- Other features: the three zones with a new mood (Riverglades, Shen'dralas, Zephras Isle) draw a mood where they drew none.
- Not covered here: Zones switch off (declared, c4610729 and cad3e26d), the preview and pages, the fade timing change (a3bcd62d), zones other than the two tested, Retail zone names, weather and inn glow with the tint.
- Tests that encode it: Tools/offline/tintexistingmatrix.lua (new), tintfloor.lua (an old save's 65% Night shows 81% and draws as before).

## States (the matrix)
Hour (8) x saved settings (nothing, own Night strength, own Night and Day colours) x zone (one that always had a mood, one that got one today).
Test: Tools/offline/tintexistingmatrix.lua forever
Test: Tools/offline/tintexistingmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tint-existing-player | zone=newMood | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the tint an existing player sees is unchanged except in the three zones that got a mood today. Not proven offline: the drawn picture in game (this compares the colour the tint draws), zones other than the two, the weather and inn glow layers.
