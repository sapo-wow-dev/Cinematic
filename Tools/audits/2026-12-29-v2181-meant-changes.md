# v2.1.81: the matrix cells that changed since v2.1.80 on purpose (declaration only: no code fix)
Fix: none. Changes the user had OK'd, compared with v2.1.80 by cards older than them.
Found by: release v2.1.81 (prerelease, "audit matrices vs v2.1.80")
Code: none
Clients: both
Base: v2.1.80

## Before / after
- Range Vision's icons that show only out of range never glow (3541295c, card 2026-12-29-range-glow.md).
- Icons on the nameplate sit 1 pixel apart, from a whole pixel (ae03344f): the row's two last ones half a pixel to the left.
- Flash in range is a switch now (04858854): off, no icon glows. v2.1.80 has no such switch, so it glowed.

## Who relies on the old behavior
- Players: Range Vision is off to start with; asked in each commit.
- Other features: none known.

## States (the matrix)
Test: Tools/offline/rangeyouiconsmatrix.lua forever
Test: Tools/offline/rangeyouiconsmatrix.lua retail
Test: Tools/offline/rangeglowmatrix.lua forever
Test: Tools/offline/rangeglowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-icon-flash | when=out target=same | flash | no flash |
| range-plate-icons | when=gone | -14.5 14.5 | -15 14 |
| range-glow-off | flash=off | glow | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/followgameupdate.lua | the nearby line with no distance | on the page | off it | the user 2026-12-29 |
| Tools/offline/headsway.lua | timers as a page hides | all | the close's own | the user 2026-12-29 |
| Tools/offline/dungeonfollowkit.lua, Dev/DungeonPlatesTest.lua | no nameplate while held back | 2 pass, 1 skip | 3 pass | the user 2026-12-29 |
| Tools/offline/titlesize.lua | Retail's Size | 1.4, past its Max | 0.7 | the user 2026-12-29 |
| Tools/offline/distanceunit.lua | Range Vision's distances | the spell list | the Range slider | the user 2026-12-29 |

## Risk
low: declarations and tests only.
