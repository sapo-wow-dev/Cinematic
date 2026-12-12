# Loot rolls: dragged while Roll Vision places them (fix card)
Fix: with Roll Vision on and Drag windows off (or Quality of Life left out, as for new installs), the loot rolls it puts top left couldn't be dragged, and a spot dropped earlier was ignored
Found by: checkup 2026-12-11; the user's pick: "Let them be dragged"
Code: QoL/CenterPanels.lua: RollsDrag, CanDrag, PlaceRolls, HookRolls, ns.DragRolls, ns.PanelSpot, ns.SavePanelSpot; Visions/RollWindow.lua: DragStack
Clients: both
Base: 0efff1d7

## Before / after
- Before: Roll Vision moves the game's loot rolls to the top left for everyone who has it on, but dragging them, or its panels beside them, did nothing with Quality of Life's Drag windows off, and an earlier dropped spot wasn't used.
- After: with Roll Vision on they can be dragged and stay where dropped, whatever Drag windows says. An earlier dropped spot counts again. Other windows follow Drag windows as before; with both off the rolls are the game's.
- Also: while the welcome window's demo holds Roll Vision's panel beside it, dragging the panel does nothing (before, with Drag windows on, it moved your real rolls' spot without showing it).

## Who relies on the old behavior
(`python -I Tools/audit.py refs DragRolls PanelSpot panelSpots RollsTopLeft dragPanels`, read.)
- Players: one who dropped the rolls somewhere, then turned Drag windows off with Roll Vision on: the rolls go back to that spot instead of the top left. Put windows back (Quality of Life page) clears it, when that page is loaded; else drag them again.
- Other features: RollWindow.lua ContainerTop reads ns.PanelSpot("GroupLootContainer") for its panels' place, the same answer now. ns.PanelSpot and ns.SavePanelSpot for other names (TalentCalc.lua): Drag windows alone, unchanged.
- Other addons: none in Support/. The roll frames get the same drag hooks Drag windows gave them.
- Tests that encode it: Tools/offline/rollliftmatrix.lua, "with it off a drop isn't read" (below).

## States (the matrix)
Drag windows on, off, or Quality of Life left out; Roll Vision on or off; the game's frame dragged, Roll Vision's panel dragged, dragged before the rolls have a place, an earlier spot, the loot window, the demo. rollliftmatrix.lua: bars, fights and panels with a saved spot.
Test: Tools/offline/rolldragmatrix.lua forever
Test: Tools/offline/rolldragmatrix.lua retail
Test: Tools/offline/rollliftmatrix.lua forever
Test: Tools/offline/rollliftmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rolls-drag | windows=off vision=on act=frame | not dragged | dragged, kept |
| rolls-drag | windows=off vision=on act=panel | not dragged | dragged, kept |
| rolls-drag | windows=off vision=on act=first | not kept | kept |
| rolls-drag | windows=off vision=on act=earlier | another spot | the dropped spot |
| rolls-drag | windows=out vision=on act=frame | not dragged | dragged, kept |
| rolls-drag | windows=out vision=on act=panel | not dragged | dragged, kept |
| rolls-drag | windows=out vision=on act=first | not kept | kept |
| rolls-drag | windows=out vision=on act=earlier | another spot | the dropped spot |
| rolls-drag | windows=on act=demo | a spot saved | nothing saved |
| roll-lift | drag=off spot=saved vision=on | TOP UIParent TOPLEFT 716.7 -144 | TOPLEFT UIParent BOTTOMLEFT 1000 500 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/rollliftmatrix.lua | vision=on drag=off spot=saved | TOP UIParent TOPLEFT 716.7 -144 | TOPLEFT UIParent BOTTOMLEFT 1000 500 | 2026-12-11, in the checkup's question "they can only be dragged with Quality of Life's Drag windows on ... What should happen?": "Let them be dragged (Recommended)" |

## Risk
low: only the loot rolls, only with Roll Vision on. Not proven offline: dragging a real roll's frame with the mouse, and whether another roll addon's frames mind (they replace the game's).
