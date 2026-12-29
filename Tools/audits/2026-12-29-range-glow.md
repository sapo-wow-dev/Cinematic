# Range Vision: when the spell icons glow (fix card)
Fix: the ready glow played by chance on icons that show only out of range, and as a row's spell changed, for everyone with spell icons
Found by: the user, 2026-12-29 ("sometimes the icons glow when i walk out of range somtimes they dont"), audit 2026-12-29
Code: Visions/RangeMarks.lua: Arrivals, ReadyGlow, MarkGlow, DrawFamily; Visions/RangePage.lua: the Flash in range chip
Clients: both
Base: 876b1d00

## Before / after
- Before: an icon up only out of range hid as you came in, with no glow, unless it had come up less than its least time (1.5 s)
  before: then it glowed. Stepping over the edge and back did that again and again. One up as you go out did the same. An icon glowed
  when its spell became one that reaches, nobody having moved.
- After: one rule for every icon. It glows as the same spell on the same enemy goes from out of range to in, on an icon that shows
  in range (Always, In range, Coming into range). The others never glow, and their Flash in range is not on the page.

## Who relies on the old behavior
- Players: rows are "out" by default, so most lose the chance glow. The user's OK, existing players too.
- Other features: the page's chip (above). Its picture never drew this glow.
- Other addons: none.
- Tests that encode it: rangeyouiconsmatrix range-icon-flash, when=out target=same. rangemotion's and rangerowkeep's rows are
  Always: unchanged.

## States (the matrix)
The icon (Under you's first, a further one, the nameplate's), its When (all seven), the walk (in after long or just out, after an
empty answer, out, out and back over the edge, a new enemy in range, another spell), the switch on or off.
Test: Tools/offline/rangeglowmatrix.lua forever
Test: Tools/offline/rangeglowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-glow | when=out walk=in, just out | glow | none |
| range-glow | when=out walk=out, back over the edge | glow | none |
| range-glow | when=leave walk=out, back over the edge | glow | none |
| range-glow | when=always walk=another spell | glow | none |
| range-glow | when=in walk=another spell | glow | none |
| range-glow | when=arrive walk=another spell | glow | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/rangeyouiconsmatrix.lua | range-icon-flash when=out target=same | flash | no flash | 2026-12-29: "Never glow. One shared rule and the spell-change fix, for existing players too" |

## Risk
low: players whose icons show only out of range lose a glow that came by chance. Not proven offline: the glow as the game draws it.
