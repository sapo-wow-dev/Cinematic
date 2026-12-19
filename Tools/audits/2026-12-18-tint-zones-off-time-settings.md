# Tint: the Zones switch off keeps the Time of day page's own settings (fix card)
Fix: with the Zones switch off, Tint.lua's Look() handed back the defaults for everything, so the Time of day page's own settings (a phase's color, a phase's strength, the clock) were ignored: a Night you made red drew the built-in Night, and the page's sliders did nothing, though both switch tooltips say the page keeps its settings.
Found by: audit 2026-12-18 (probe: red Night, Zones on drew red, Zones off drew the built-in)
Code: Atmosphere/Tint.lua: TimeLook (new), PhaseColor, PhaseStrength, GetClockTime
Clients: both
Base: HEAD

## Before / after
- Before: Zones off, Time of day on: the time of day drew the built-in phase colors, strengths and the game clock, whatever the Time of day page said.
- After: the same player's own phase colors, strengths and clock apply with Zones off, as with Zones on. The zone moods stay off with it (zone tints, places, per-place looks: Look() as before).

## Who relies on the old behavior
(`python -I Tools/audit.py refs Look PhaseColor PhaseStrength tintClock`, every hit read.)
- Players: DECLARED change (Tools/upgrade-declared.txt): a player with the Zones switch off and own Time of day settings now sees them applied. Their saved keys are not touched. A player with Zones on, or with no own settings, sees nothing different.
- Other features: the Time of day page's day bar and cards (ns.GetTimeOfDayColorAt uses PhaseColor): now match what is drawn. Zone moods, places, holidays still go through Look().
- Other addons: none.
- Tests that encode it: tintcolor.lua ("Zones off draws the time of day alone": default settings, unchanged), tintpages.lua, tintfloor.lua, atmopreview.lua: all pass as they are.

## States (the matrix)
The Zones switch (on, off) against the player's own Night color, Night strength, or neither.
Test: Tools/offline/tintzonesoffmatrix.lua forever
Test: Tools/offline/tintzonesoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tint-zones-off-time | zones=off own=color | night=0.800,0.832,0.952 | night=1.000,0.600,0.600 |
| tint-zones-off-time | zones=off own=strength | night=0.800,0.832,0.952 | night=0.750,0.790,0.940 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with Zones off AND their own Time of day settings notice, and what they see is what their page says. Not proven offline: the clock ("local") through TimeLook, and the draw in game with Zones off.
