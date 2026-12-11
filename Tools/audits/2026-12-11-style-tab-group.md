# Settings: a Style tab over several looks stands for all of them (fix card)
Fix: on an icon with several looks, the one Style tab greyed and right-clicked by its first look alone: Quest Vision's greyed with Quest Item Style on, and its right-click turned Quest Talk Style on or off only
Found by: checkup 2026-12-11 (release review of 5a57ca8b)
Code: Style/StylePages.lua: ns.PageTabs (the Style tab's off, right-click and tip)
Clients: both
Base: c82cf55220318e57c32fc3cfe85d19b13c314bef

## Before / after
- Before: Quest Vision with Quest Talk Style off and Quest Item Style on: its Style tab greyed (reads as off) and its tip said off; a right-click turned Quest Talk Style on. Both on: a right-click turned only Quest Talk Style off.
- After: greyed only with every look off; a right-click turns all the looks that are on off, and the next brings just those back (db.groupKept, as an icon over tabs with switches does); with none kept, the first look on. Its tip says "On/Off. Right-click to turn all its tabs off/on." (lines already translated).

## Who relies on the old behavior
(`python -I Tools/audit.py refs PageTabs FlipPageSwitch PageSwitchOff styleRow`, every hit read.)
- Players: right-clicking the Style tab on Unit Frames, Nameplates or Quest Vision (new in 5a57ca8b, unreleased).
- Other features: Unit Frames' cast looks sit under Unit Style's switch (Core.lua's tree): there the first look already stood for all, every cell unchanged. Nameplates' looks: not in the matrix (their switches' tree not read here).
- Other addons: none.
- Tests that encode it: Tools/offline/styletabs.lua (tabs, names, which page opens: no switch states), Dev/Sweep.lua (every tab canFlip: still set), Tools/offline/stylebacklinks.lua.

## States (the matrix)
Each look's switch on or off, on Unit Frames (3 looks) and Quest Vision (2 looks); the tab's grey, then two right-clicks.
Test: Tools/offline/styletabgroupmatrix.lua forever
Test: Tools/offline/styletabgroupmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-tab-group-quest | t=off i=on | greyed, 1: ti, 2: i | lit, 1: -, 2: i |
| style-tab-group-quest | t=on i=on | lit, 1: i, 2: ti | lit, 1: -, 2: ti |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Unit Frames' 8 cells unchanged; Quest Vision's two declared. Not proven offline: Nameplates' row (Quick first, six looks; their switches' tree not in the matrix), the tip's line in game.
