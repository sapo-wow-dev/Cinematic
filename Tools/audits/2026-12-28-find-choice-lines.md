# The settings search finds a line of choices with no saved key of its own (fix card)
Fix: searching meters, metres or yards didn't find the distance unit (B287). A card page's line of choices got its name for the search only with a saved key.
Found by: release v2.1.79's audit, 2026-12-28
Code: UI/CardKit.lua: Picks
Clients: both
Base: f51b2fc9

## Before / after
- Before: meters and metres found EllesmereUI meters, yards Unit Frames. Distance unit, Menu look and the like weren't in the search on their own page.
- After: all three find Distance unit. No other search in the list lands elsewhere.

## Who relies on the old behavior
- Players: none known.
- Other features: UI/Find.lua's ranking, unchanged.
- Other addons: none.
- Tests that encode it: findrankmatrix.lua's three pins (below).

## States (the matrix)
Every search findrank.lua pins and every synonym.
Test: Tools/offline/findrankmatrix.lua forever
Test: Tools/offline/findrankmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| findrank-top | query=meters | EllesmereUI meters [Advanced Frames] | Distance unit [CineMode] |
| findrank-top | query=metres | EllesmereUI meters [Advanced Frames] | Distance unit [CineMode] |
| findrank-top | query=yards | Unit Frames [HUD:units] (page) | Distance unit [CineMode] |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/findrankmatrix.lua | meters, metres | EllesmereUI meters | Distance unit | the user 2026-12-28 |
| Tools/offline/findrankmatrix.lua | yards | Unit Frames | Distance unit | the user 2026-12-28 |

## Risk
low: a few more lines found by name.
