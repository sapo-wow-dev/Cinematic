# Range Vision: Color changes the color drawn (fix card)
Fix: Color did nothing for a Click or the Distance shown only in range
Found by: audit 2026-12-29 (the user picked it)
Code: Visions/RangePage.lua: InsideOnly, RowDots, DrawScene
Clients: both
Base: 7cb91f07

## Before / after
- Before: the page wrote the out of range color; these draw in their in range one.
- After: it writes the one drawn.

## Who relies on the old behavior
- Players: a color picked there before (which did nothing) stays unused; the drawing doesn't change by itself
- Other features: none
- Other addons: none found.
- Tests that encode it: rangepage.lua passes as it was

## States (the matrix)
The look and its When.
Test: Tools/offline/rangecolormatrix.lua forever
Test: Tools/offline/rangecolormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-in-color | look=click when=in | out of range color | in range color |
| range-in-color | look=distance when=in | out of range color | in range color |
| range-in-color | look=distance when=arrive | out of range color | in range color |
| range-in-color | look=distance when=pressin | out of range color | in range color |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the page alone.
Cost: none (a click on the page).
