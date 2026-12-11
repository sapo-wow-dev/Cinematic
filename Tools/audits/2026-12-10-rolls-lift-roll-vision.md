# Windows: the loot roll lift counts Roll Vision's panels under the rolls (fix card)
Fix: with Drag windows off and Roll Vision's Popup location on Down, our panels hung under the game's roll frames over the action bars; with the bars unmoved the game had put its frames just above them, so the lift never ran
Found by: a player's Discord shot, 2026-12-10 (v2.1.49, bars unmoved)
Code: QoL/CenterPanels.lua: PlaceRolls (the Drag windows off branch), ns.LiftRolls (new); Visions/RollWindow.lua: ns.RollPanelBottom (new), Layout, Close, ns.RefreshRollWindow
Clients: both
Base: c530fbc5

## Before / after
- Before: the lift looked only at the holder's bottom: under the bars' top, it was set 15 over them; else left. Roll Vision's panels (Down) sit GAP under the lowest roll frame and were never counted, so they covered the bars whenever the game's frames sat just above them.
- After: Popup location Down and the panels shown: the lift takes the lower of the holder's bottom and the panels' bottom, and lifts the holder till that is 15 over the bars. No room for that under the screen's top: the holder alone is lifted as before (if it's under the bars), else the game's spot. The panels growing (picks coming in) or showing places it again (Layout, only on a new height).

## Who relies on the old behavior
(`python -I Tools/audit.py refs PlaceRolls GroupLootContainer RollsTop`, read every hit.)
- Players: Popup location Right / Left / Separate window: unchanged (RollPanelBottom nil). Drag windows on: unchanged (their spot wins). Down with the panels clear of the bars: unchanged.
- Other features: Visions/RollWindow.lua Place follows the holder, so our panels move up with it. The welcome window's demo (ns.rollDemoSpot): not counted.
- Other addons: unchanged (the holder moves or not).
- Tests that encode it: Tools/offline/rollliftmatrix.lua: new dim panel (none / down / huge); panel=none cells are the old ones. Dev/RollSpotTest.lua: new step 3, vision.

## States (the matrix)
The old dims (Drag windows, spot, bars, fight) by Roll Vision's panels: none, 120 under the holder, 1100 under it (no room).
Test: Tools/offline/rollliftmatrix.lua forever
Test: Tools/offline/rollliftmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| roll-lift | drag=off bars=default panel=down | game's spot | BOTTOM UIParent BOTTOM 0 269 |
| roll-lift | drag=off bars=moved panel=down | BOTTOM UIParent BOTTOM 0 149 | BOTTOM UIParent BOTTOM 0 269 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Drag windows off, Popup location Down, a roll up whose panels would reach the bars. Not proven offline: the real panels' bottom (the matrix stands it in); whether GetBottom answers at once after the holder's SetPoint; the lifted rolls against the extra action button, encounter bar or talking head. The kit test rollspot step vision measures it in game.
Performance: PlaceRolls (per placing of the holder) adds one RollPanelBottom: a GetHeight, two GetEffectiveScale and the roll frames' box (up to 10 frames' four edges, only while a roll's up); Layout (ten times a second during a roll) adds one number compare, and PlaceRolls only on a new height. No tables, no strings.
