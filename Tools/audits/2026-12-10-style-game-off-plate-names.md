# Style: Nameplates kept On while Name Style's All names outline or shadow reach the plates (fix card)
Fix: a player with Name Style's All names Outline or Shadow set, and the plates otherwise at the game's look, had Nameplates turned Off by the settle, and the names on the plates lost that outline and shadow
Found by: checkup 2026-12-10 (b459d96a..476a363a)
Code: Style/StylePages.lua: ns.styleChanges.handlePlateStyle (Smart's part); Plates/PlateRowLook.lua: ns.PlateNamesLayerOn (new, AllNames as NamesLayer reads it)
Clients: both
Base: e56d1280

## Before / after
- Before: All names' outline and shadow reach the game's names on the plates only through Smart's rows pass (PlateRowLook.lua's NamesLayer, run from PlateParts.lua's RefreshTargetArrow while plateMarks is on, under the Nameplates switch). The check for "Nameplates changes something" didn't count them, so with no Smart row shown and the plates at the game's look, the settle (login on the update, a profile loaded or reset, The game's theme, a page's Default) turned Nameplates Off and the outline and shadow went with it.
- After: with Smart on, All names handing the plates an outline or a shadow (set on All names or from the name theme, not the game's) counts as a change: Nameplates stays On. With Name Style off, Smart off or both at the game's, the page still goes Off.

## Who relies on the old behavior
(`python -I Tools/audit.py refs styleChanges.handlePlateStyle plateNameOutline plateNameShadow PlateRowHasLook`, read.)
- Players: those with an All names outline or shadow and otherwise game plates: they keep Nameplates On, so their names keep the look they chose.
- Other features: ns.SettleStyleToGame's callers (as the plate-marks card). Name Style's own page and its other settings untouched.
- Other addons: none.
- Tests that encode it: stylegameoffmatrix.lua and stylegameplatemarksmatrix.lua set no All names outline or shadow (kept, checked below).

## States (the matrix)
Name Style on/off, All names' Outline game/set, Shadow game/set, Smart on/off; the plates otherwise at the game's look, no Smart row shown, the page on, then the settle.
Test: Tools/offline/stylegameplatenamesmatrix.lua forever
Test: Tools/offline/stylegameplatenamesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-game-off-plate-names | names=on outline=set smart=on | switch=off drawn=no | switch=on drawn=yes |
| style-game-off-plate-names | names=on shadow=set smart=on | switch=off drawn=no | switch=on drawn=yes |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with an All names outline or shadow and plates otherwise at the game's look; they keep Nameplates On. Not proven offline: the outline and shadow on real plates after the login settle (the stand-in has no plates; drawn= reads PlateRowLookFor(false), what the pass hands a plate). Left as it was: a row with a Look of its own keeps the page On even with the marks shown nowhere (the user's call, asked separately).
Cost: SettleStyleToGame's callers only: two NameLookValue reads (a few table lookups), no garbage.
