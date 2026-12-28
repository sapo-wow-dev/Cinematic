# Range Vision: icons and distance in their place (fix card)
Fix: icons slid onto one still fading, the distance stood beside the first icon, Below lay on the cast bar, the first ready flash was missing, an attack pressed too far was not red
Found by: audit 2026-12-28 (Range Vision, bugs like B267-B269)
Code: Visions/RangeMarks.lua: DrawFamily, PlaceYou, MarkUp, CastBelow; Visions/RangeHint.lua: Motion, Redraw
Clients: both
Base: 1a0632fe

## Before / after
- Before: coming into range, the icons left jumped at once over the one fading out; the first icon hidden by its Show in left a hole; the distance was 40 px right of your spot, on the icon when long; Below was on the cast bar from Large nameplates up; an icon first shown as you come into range had no flash; Press too far icons kept their own colors.
- After: an icon keeps its place till it is gone; the distance is under your spot; Below is under the cast bar at every size; the first time flashes too; Press too far is red with Red out of range on.

## Who relies on the old behavior
- Players: Range Vision is off to start with; those with icons picked see them hold still for 0.35 s more. No setting or default changes.
- Other features: the page's picture already drew the distance under the icon and the pressed icon red.
- Other addons: none.
- Tests that encode it: none (rangehint, rangerows, rangekeep, rangepress, rangeplaterows pass as they were).

## States (the matrix)
Under you: the first icon's When, with an icon, the distance or both, far, fading, in, hidden by Show in. Plate: which of three goes. Flash and red: When, first or second time, new target. Below: nameplate size, cast bar style, how big it is drawn.
Test: Tools/offline/rangeyouiconsmatrix.lua forever
Test: Tools/offline/rangeyouiconsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-you-icons | when=fading | * | * |
| range-you-icons | when=hidden | * | * |
| range-you-icons | with=distance | * | * |
| range-you-icons | with=both | * | * |
| range-plate-icons | when=fading | * | * |
| range-icon-flash | when=in time=first target=same | no flash | flash |
| range-icon-flash | when=arrive time=first target=same | no flash | flash |
| range-icon-red | when=pressout red=on | up, own colors | up, red |
| range-below-cast | size=Large | 18 under, ON THE CAST BAR | * |
| range-below-cast | size=ExtraLarge | 18 under, ON THE CAST BAR | * |
| range-below-cast | size=Huge | 18 under, ON THE CAST BAR | * |
| range-below-cast | size=Medium drawn=1.2 | 18 under, ON THE CAST BAR | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only icons that go while others stay. Not proven offline: the game's own cast bar sizes, a real fade's end.
Cost: one compare a frame while the mark fades; one more draw of the icons as a fade ends.
