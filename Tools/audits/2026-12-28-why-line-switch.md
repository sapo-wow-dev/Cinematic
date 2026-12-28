# /cine why: a Quality of Life row that's off says so by name (fix card)
Fix: Fishing, Hunter, Druid, Keyboard Map and Wheels said "Its Enable Page switch is off", a switch they no longer have (B290).
Found by: release v2.1.79's audit, 2026-12-28
Code: UI/WhyFeatures.lua: SwitchRow, the Quality of Life provider
Clients: both
Base: f51b2fc9

## Before / after
- Before: "Its Enable Page switch is off".
- After: "Fishing is off" (a text already in every language). Pages with an Enable Page switch say what they did.

## Who relies on the old behavior
- Players: none; the link still opens the same place.
- Other features: SwitchRow's other callers (the hubs' pages and tabs) don't pass line.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Each of the five rows, and a Vision page's; its switch on or off.
Test: Tools/offline/whyqolmatrix.lua forever
Test: Tools/offline/whyqolmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| why-qol-switch | row=Fishing switch=off | off: Its Enable Page switch is off | off: Fishing is off |
| why-qol-switch | row=Hunter switch=off | off: Its Enable Page switch is off | off: Hunter is off |
| why-qol-switch | row=Druid switch=off | off: Its Enable Page switch is off | off: Druid is off |
| why-qol-switch | row=Keyboard_Map switch=off | off: Its Enable Page switch is off | off: Keyboard Map is off |
| why-qol-switch | row=Wheels switch=off | off: Its Enable Page switch is off | off: Wheels is off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: words only.
