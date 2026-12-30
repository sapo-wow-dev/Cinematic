# Nameplates: the title follows its name's color (fix card)
Fix: a title stayed yellow under a name gone green, reputation up
Found by: audit 2026-12-29 (the user picked it)
Code: Plates/PlateParts.lua: ns.platePartsDrawLines
Clients: both
Base: 7cb91f07

## Before / after
- Before: the title was drawn again only when its name changed size.
- After: also when the name's color changed.

## Who relies on the old behavior
- Players: none
- Other features: PlateGuild.lua's line and name icons
- Other addons: none found.
- Tests that encode it: none

## States (the matrix)
The name's color changes or not; the title in its name's color or its own.
Test: Tools/offline/titlecolormatrix.lua forever
Test: Tools/offline/titlecolormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| title-color | change=green line=name's | yellow, laid out 0 | green, laid out 1 |
| title-color | change=green line=own | own, laid out 0 | own, laid out 1 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low. The name's own color staying old (the same report) isn't explained by this. In game (qefe4, Forever): the name's color changed with nothing told, the title followed with it in 0.26 s.
Cost: three compares a drawn name, 4 times a second; one title laid out a color change.
