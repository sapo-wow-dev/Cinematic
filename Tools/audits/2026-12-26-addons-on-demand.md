# Addons page: an addon that loads when needed isn't Off (fix card)
Fix: an addon ticked on that loads on demand was listed as Off
Found by: audit 2026-12-26
Code: UI/AddonsPage.lua: AP.Installed (waits), AP.StateOf, AP.List, AP.Tabs, the detail view
Clients: both
Base: abc4838b

## Before / after
- Before: pill "Off", under the Off filter, though it is ticked on.
- After: "On demand", "Loads when needed", listed with the loaded ones; Off holds only the ones that are off. Its page stays read only until it loads.

## Who relies on the old behavior
- Players: the Loaded and Off counts move by such addons. No saved setting changes.
- Other features: SL.Installed (dev) takes the same list; its own filters read only loaded.
- Other addons: none is loaded or changed by this.
- Tests that encode it: none changed.

## States (the matrix)
What the game says about it (GetAddOnInfo's reason), for a supported addon, one with no support, a suite and a
module; and the filter the page opens on. An addon whose needed addon is off (DEP_DISABLED) stays Off.
Test: Tools/offline/addonsondemandmatrix.lua forever
Test: Tools/offline/addonsondemandmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| addons-on-demand | who=single reason=DEMAND_LOADED | * | * |
| addons-on-demand | who=single reason=DEP_DEMAND_LOADED | * | * |
| addons-on-demand | who=unread reason=DEMAND_LOADED | * | * |
| addons-on-demand | who=unread reason=DEP_DEMAND_LOADED | * | * |
| addons-on-demand | who=suite reason=DEMAND_LOADED | * | * |
| addons-on-demand | who=suite reason=DEP_DEMAND_LOADED | * | * |
| addons-on-demand | who=module reason=DEMAND_LOADED | * | * |
| addons-on-demand | who=module reason=DEP_DEMAND_LOADED | * | * |
| addons-opens-on | one=DEMAND_LOADED | off | loaded |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a word and which filter lists it. The reason strings are the ones the game's own addon list and compartment read (Forever's export); not seen in game, and retail's code isn't on this PC to read.
